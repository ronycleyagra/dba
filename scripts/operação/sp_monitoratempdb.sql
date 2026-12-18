/**
* Stored Procedures que verifica se o tamanho da tempdb é maior que o limite preestabelecido na tabela de configuração.
* Caso esse limite seja ultrapassado, o processo que executa a consulta recebe kill e um email enviado para o dba
* O ideal é que essa consulta seja executada por um job
*/
IF DB_ID(N'DB_Monitoramento') IS NULL CREATE DATABASE DB_Monitoramento;
GO

USE [DB_Monitoramento]
GO

/****** 
    Objeto: StoredProcedure [dbo].[usp_ControleTempDBPorSessao]
    Data do Script: 17/12/2026 16:20:27
******/

SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

/**
* 1ª Parte: criação das tabelas de apoio
*/

IF OBJECT_ID(N'dbo.TempDBControleConfig',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.TempDBControleConfig (
        ID int PRIMARY KEY CHECK(ID=1), LimiteMB decimal(19,2) NOT NULL CHECK(LimiteMB>0),
        Simulacao bit NOT NULL, PerfilMail sysname NULL, Destinatarios nvarchar(4000) NULL
    );
END;

IF OBJECT_ID(N'dbo.TempDBLoginsProtegidos',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.TempDBLoginsProtegidos(LoginName sysname PRIMARY KEY);
END;

IF OBJECT_ID(N'dbo.TempDBControleHistorico',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.TempDBControleHistorico(
        ID bigint IDENTITY PRIMARY KEY, DataEvento datetime2 NOT NULL DEFAULT SYSDATETIME(),
        SPID smallint NOT NULL, LoginName sysname, LoginTime datetime, HostName nvarchar(128),
        Aplicacao nvarchar(128), BaseDados sysname, InternoMB decimal(19,2), UsuarioMB decimal(19,2),
        TotalMB decimal(19,2), Consulta nvarchar(max), Acao nvarchar(40), Erro nvarchar(4000), ErroMail nvarchar(4000)
    );
END
GO

/**
* 2ª Parte: Insert dos valores nas tabelas de apoio
*/
IF NOT EXISTS (SELECT 1 FROM dbo.TempDBControleConfig WHERE ID = 1)
    INSERT dbo.TempDBControleConfig (ID, LimiteMB, Simulacao, PerfilMail, Destinatarios)
    VALUES (1, 25600, 1, NULL, NULL);
IF NOT EXISTS (SELECT 1 FROM dbo.TempDBLoginsProtegidos WHERE LoginName = N'sa')
    INSERT dbo.TempDBLoginsProtegidos (LoginName) VALUES (N'sa');
GO

/**
* 3ª Parte: Criação da store procedure
*/
CREATE OR ALTER PROCEDURE [dbo].[usp_ControleTempDBPorSessao]
AS
BEGIN

    SET NOCOUNT ON;

    DECLARE
        @limite DECIMAL(19,2),
        @sim    BIT,
        @perfil SYSNAME,
        @dest   NVARCHAR(4000);

    SELECT
        @limite = LimiteMB,
        @sim    = Simulacao,
        @perfil = PerfilMail,
        @dest   = Destinatarios
    FROM
        dbo.TempDBControleConfig
    WHERE
        ID = 1;

    IF @limite IS NULL OR @sim IS NULL
        THROW 50001, 'Configuracao ausente.', 1;

    DECLARE
        @spid    SMALLINT,
        @login   SYSNAME,
        @lt      DATETIME,
        @host    NVARCHAR(128),
        @app     NVARCHAR(128),
        @db      SYSNAME,
        @interno DECIMAL(19,2),
        @usuario DECIMAL(19,2),
        @total   DECIMAL(19,2),
        @sql     NVARCHAR(MAX),
        @acao    NVARCHAR(40),
        @erro    NVARCHAR(4000),
        @id      BIGINT,
        @cmd     NVARCHAR(100),
        @msg     NVARCHAR(MAX);

    ;WITH tarefas AS
    (
        SELECT
            session_id,

            SUM(
                CONVERT(BIGINT, internal_objects_alloc_page_count)
                - internal_objects_dealloc_page_count
            ) AS ip,

            SUM(
                CONVERT(BIGINT, user_objects_alloc_page_count)
                - user_objects_dealloc_page_count
            ) AS up

        FROM
            tempdb.sys.dm_db_task_space_usage

        GROUP BY
            session_id
    ),

    consumo AS
    (
        SELECT
            s.session_id,

            (
                CONVERT(BIGINT, s.internal_objects_alloc_page_count)
                - s.internal_objects_dealloc_page_count
                + COALESCE(t.ip, 0)
            ) / 128.0 AS im,

            (
                CONVERT(BIGINT, s.user_objects_alloc_page_count)
                - s.user_objects_dealloc_page_count
                + COALESCE(t.up, 0)
            ) / 128.0 AS um

        FROM
            tempdb.sys.dm_db_session_space_usage s

            LEFT JOIN tarefas t
                ON t.session_id = s.session_id
    )

    SELECT
        s.session_id,
        s.login_name,
        s.login_time,
        s.host_name,
        s.program_name,
        DB_NAME(COALESCE(r.database_id, s.database_id)) AS dbname,
        CONVERT(
            DECIMAL(19,2),
            CASE
                WHEN c.im < 0 THEN 0
                ELSE c.im
            END
        ) AS im,
        CONVERT(
            DECIMAL(19,2),
            CASE
                WHEN c.um < 0 THEN 0
                ELSE c.um
            END
        ) AS um,
        txt.text AS consulta
    INTO
        #candidatos
    FROM
        consumo c
        INNER JOIN sys.dm_exec_sessions s ON s.session_id = c.session_id

        OUTER APPLY
        (
            SELECT TOP (1) database_id,sql_handle
            FROM
                sys.dm_exec_requests
            WHERE
                session_id = s.session_id
            ORDER BY
                request_id
        ) r

        OUTER APPLY
        (
            SELECT TOP (1) most_recent_sql_handle
            FROM
                sys.dm_exec_connections
            WHERE
                session_id = s.session_id
            ORDER BY
                connect_time DESC
        ) cn

        OUTER APPLY sys.dm_exec_sql_text(COALESCE(r.sql_handle, cn.most_recent_sql_handle)) txt
    WHERE
        s.is_user_process = 1
        AND s.session_id > 50
        AND s.session_id <> @@SPID
        AND s.status <> 'Dormant'

        AND NOT EXISTS
        (
            SELECT 1
            FROM
                dbo.TempDBLoginsProtegidos p
            WHERE
                p.LoginName COLLATE Latin1_General_CI_AS
                    IN (s.login_name, s.original_login_name)
        )

        AND
        (
            CASE
                WHEN c.im < 0 THEN 0
                ELSE c.im
            END
            +
            CASE
                WHEN c.um < 0 THEN 0
                ELSE c.um
            END
        ) >= @limite;

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR

        SELECT
            session_id,
            login_name,
            login_time,
            host_name,
            program_name,
            dbname,
            im,
            um,
            consulta
        FROM
            #candidatos;

    OPEN cur;
    FETCH NEXT FROM cur INTO
        @spid,
        @login,
        @lt,
        @host,
        @app,
        @db,
        @interno,
        @usuario,
        @sql;
    WHILE @@FETCH_STATUS = 0
    BEGIN

        SET @total = @interno + @usuario;
        SET @erro  = NULL;
        SET @acao  = N'SIMULACAO';

        IF @sim = 0
        BEGIN

            SET @acao = N'IGNORADA';
            BEGIN TRY
                -- Revalidar identidade, proteção e consumo
                -- imediatamente antes do KILL.
                IF EXISTS
                (
                    SELECT 1
                    FROM
                        sys.dm_exec_sessions s

                        INNER JOIN tempdb.sys.dm_db_session_space_usage u
                            ON u.session_id = s.session_id

                        OUTER APPLY
                        (
                            SELECT

                                SUM(
                                    CONVERT(
                                        BIGINT,
                                        internal_objects_alloc_page_count
                                    )
                                    - internal_objects_dealloc_page_count
                                ) AS ip,

                                SUM(
                                    CONVERT(
                                        BIGINT,
                                        user_objects_alloc_page_count
                                    )
                                    - user_objects_dealloc_page_count
                                ) AS up

                            FROM
                                tempdb.sys.dm_db_task_space_usage

                            WHERE
                                session_id = s.session_id
                        ) t

                        CROSS APPLY
                        (
                            SELECT

                                CONVERT(
                                    BIGINT,
                                    u.internal_objects_alloc_page_count
                                )
                                - u.internal_objects_dealloc_page_count
                                + COALESCE(t.ip, 0) AS ip,

                                CONVERT(
                                    BIGINT,
                                    u.user_objects_alloc_page_count
                                )
                                - u.user_objects_dealloc_page_count
                                + COALESCE(t.up, 0) AS up
                        ) x
                    WHERE
                        s.session_id = @spid
                        AND s.login_time = @lt
                        AND s.login_name = @login
                        AND s.is_user_process = 1
                        AND s.session_id <> @@SPID
                        AND s.status <> 'Dormant'

                        AND NOT EXISTS
                        (
                            SELECT 1
                            FROM
                                dbo.TempDBLoginsProtegidos p
                            WHERE
                                p.LoginName COLLATE Latin1_General_CI_AS
                                    IN (
                                        s.login_name,
                                        s.original_login_name
                                    )
                        )

                        AND
                        (
                            CASE
                                WHEN x.ip < 0 THEN 0
                                ELSE x.ip
                            END
                            +
                            CASE
                                WHEN x.up < 0 THEN 0
                                ELSE x.up
                            END
                        ) / 128.0 >= @limite
                )
                BEGIN /* Se existir alguem com @limite > que o limite definido tabela config, entra nesse begine e mata o processo*/
                    SET @cmd = N'KILL ' + CONVERT(NVARCHAR(10), @spid);
                    EXEC sys.sp_executesql @cmd;
                    SET @acao = N'KILL_SOLICITADO';
                END;
            END TRY
            BEGIN CATCH
                SET @acao = N'ERRO_KILL';
                SET @erro = ERROR_MESSAGE();
            END CATCH;
        END;

        INSERT INTO dbo.TempDBControleHistorico
        (
            SPID,
            LoginName,
            LoginTime,
            HostName,
            Aplicacao,
            BaseDados,
            InternoMB,
            UsuarioMB,
            TotalMB,
            Consulta,
            Acao,
            Erro
        )
        VALUES
        (
            @spid,
            @login,
            @lt,
            @host,
            @app,
            @db,
            @interno,
            @usuario,
            @total,
            @sql,
            @acao,
            @erro
        );

        SET @id = SCOPE_IDENTITY();

        /*
        IF NULLIF(@perfil, N'') IS NOT NULL AND NULLIF(@dest, N'') IS NOT NULL

        BEGIN TRY

            SET @msg = CONCAT(
                N'Servidor: ', @@SERVERNAME,
                CHAR(13),
                CHAR(10),
                N'SPID: ', @spid,
                N' | Login: ', @login,
                N' | Consumo MB: ', @total,
                N' | Acao: ', @acao,
                N' | Historico ID: ', @id
            );

            EXEC msdb.dbo.sp_send_dbmail
                @profile_name = @perfil,
                @recipients   = @dest,
                @subject      = N'DBA - Limite de TempDB por sessao',
                @body         = @msg;

        END TRY

        BEGIN CATCH

            UPDATE dbo.TempDBControleHistorico
            SET
                ErroMail = ERROR_MESSAGE()
            WHERE
                ID = @id;

        END CATCH;
        */

        FETCH NEXT FROM cur INTO
            @spid,
            @login,
            @lt,
            @host,
            @app,
            @db,
            @interno,
            @usuario,
            @sql;

    END;


    CLOSE cur;

    DEALLOCATE cur;

END;

GO
/**
* 4ª Parte: Criação do job
*/

USE msdb;
GO
IF NOT EXISTS(SELECT 1 FROM dbo.sysjobs WHERE name=N'DBA_CONTROLE_TEMPDB_POR_SESSAO')
BEGIN
    DECLARE @job uniqueidentifier,@owner sysname=SUSER_SNAME(0x01);
    BEGIN TRAN;
    BEGIN TRY
        EXEC dbo.sp_add_job @job_name=N'DBA_CONTROLE_TEMPDB_POR_SESSAO',@enabled=0,@owner_login_name=@owner,@description=N'Contencao reativa de consumo da TempDB por sessao.',@job_id=@job OUTPUT;
        EXEC dbo.sp_add_jobstep @job_id=@job,@step_name=N'Verificar sessoes',@subsystem=N'TSQL',@database_name=N'DB_Monitoramento',@command=N'EXEC dbo.usp_ControleTempDBPorSessao;',@on_success_action=1,@on_fail_action=2;
        EXEC dbo.sp_add_jobschedule @job_id=@job,@name=N'TempDB_Controle_1min',@freq_type=4,@freq_interval=1,@freq_subday_type=4,@freq_subday_interval=1,@active_start_time=0;
        EXEC dbo.sp_add_jobserver @job_id=@job;
    COMMIT;
    END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO