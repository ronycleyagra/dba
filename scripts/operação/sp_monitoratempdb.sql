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

-- EXEC usp_ControleTempDBPorSessao
ALTER PROCEDURE [dbo].[usp_ControleTempDBPorSessao]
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