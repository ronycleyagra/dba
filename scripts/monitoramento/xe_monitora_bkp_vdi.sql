
/*
Cria um evento extendido para monitoramento de backups VDI
*/
USE master;
GO

SET NOCOUNT ON;

------------------------------------------------------------
-- 1. CONFIGURAÇÕES DO MONITORAMENTO
------------------------------------------------------------

DECLARE @NomeSessao SYSNAME =
    N'DBA_MONITORAMENTO_BACKUP_VSS_VDI';

DECLARE @PastaXE NVARCHAR(4000);

DECLARE @ArquivoXE NVARCHAR(4000);

DECLARE @SQL NVARCHAR(MAX);

DECLARE @Acoes NVARCHAR(MAX);

------------------------------------------------------------
-- 2. IDENTIFICAR A PASTA DO ERRORLOG
--
-- Utiliza uma pasta na qual o serviço do SQL Server
-- normalmente já possui permissão de escrita.
------------------------------------------------------------

SET @PastaXE = CONVERT(
    NVARCHAR(4000),
    SERVERPROPERTY('ErrorLogFileName')
);

SET @PastaXE = LEFT(
    @PastaXE,
    LEN(@PastaXE) -
    CHARINDEX('\', REVERSE(@PastaXE)) + 1
);

------------------------------------------------------------
-- OPCIONAL: DEFINIR UMA PASTA PERSONALIZADA
--
-- A pasta deverá existir e o serviço do SQL Server
-- deverá possuir permissão de escrita.
------------------------------------------------------------

SET @PastaXE = N'Z:\Temp\';

SET @ArquivoXE = @PastaXE + @NomeSessao + N'.xel';

------------------------------------------------------------
-- 3. VERIFICAR SE A SESSÃO JÁ EXISTE
--
-- Evita excluir uma sessão existente e perder
-- configurações anteriores.
------------------------------------------------------------

IF EXISTS
(
    SELECT 1
    FROM sys.server_event_sessions
    WHERE name = @NomeSessao
)
BEGIN
    THROW 50001,
        'A sessão de Extended Events já existe.',
        1;
END;

------------------------------------------------------------
-- 4. VERIFICAR A DISPONIBILIDADE DO EVENTO DE BACKUP
------------------------------------------------------------

IF NOT EXISTS
(
    SELECT 1
    FROM sys.dm_xe_objects O
    INNER JOIN sys.dm_xe_packages P
        ON P.guid = O.package_guid
    WHERE P.name = 'sqlserver'
        AND O.object_type = 'event'
        AND O.name = 'backup_restore_progress_trace'
)
BEGIN
    THROW 50002,
        'Evento de progresso de backup indisponível.',
        1;
END;

------------------------------------------------------------
-- 5. DEFINIR AS INFORMAÇÕES ADICIONAIS
--    CAPTURADAS EM CADA EVENTO
------------------------------------------------------------

SET @Acoes = N'
    sqlserver.client_app_name,
    sqlserver.client_hostname,
    sqlserver.session_id,
    sqlserver.server_principal_name,
    sqlserver.database_name,
    sqlserver.sql_text';

------------------------------------------------------------
-- Inclui o PID do processo cliente, caso a ação
-- esteja disponível nesta instalação.
------------------------------------------------------------

IF EXISTS
(
    SELECT 1
    FROM sys.dm_xe_objects O
    INNER JOIN sys.dm_xe_packages P
        ON P.guid = O.package_guid
    WHERE P.name = 'sqlserver'
        AND O.object_type = 'action'
        AND O.name = 'client_pid'
)
BEGIN
    SET @Acoes += N', sqlserver.client_pid';
END;

------------------------------------------------------------
-- 6. MONTAR A SESSÃO DE EXTENDED EVENTS
------------------------------------------------------------

SET @SQL = N'

CREATE EVENT SESSION ' + QUOTENAME(@NomeSessao) + N'
ON SERVER

------------------------------------------------------------
-- EVENTO 1: PROGRESSO DE BACKUP E RESTORE
--
-- Captura eventos internos relacionados às operações
-- de backup e restauração.
------------------------------------------------------------

ADD EVENT sqlserver.backup_restore_progress_trace
(
    ACTION (' + @Acoes + N')
),

------------------------------------------------------------
-- EVENTO 2: COMANDOS SQL DE BACKUP
--
-- O filtro evita capturar todos os batches SQL.
------------------------------------------------------------

ADD EVENT sqlserver.sql_batch_starting
(
    ACTION (' + @Acoes + N')

    WHERE
    (
        [sqlserver].[like_i_sql_unicode_string]
        (
            [batch_text],
            N''%BACKUP%DATABASE%''
        )
        OR
        [sqlserver].[like_i_sql_unicode_string]
        (
            [batch_text],
            N''%BACKUP%LOG%''
        )
    )
),

------------------------------------------------------------
-- EVENTO 3: CHAMADAS RPC RELACIONADAS A BACKUP
------------------------------------------------------------

ADD EVENT sqlserver.rpc_starting
(
    ACTION (' + @Acoes + N')

    WHERE
    (
        [sqlserver].[like_i_sql_unicode_string]
        (
            [statement],
            N''%BACKUP%DATABASE%''
        )
        OR
        [sqlserver].[like_i_sql_unicode_string]
        (
            [statement],
            N''%BACKUP%LOG%''
        )
    )
),

------------------------------------------------------------
-- EVENTO 4: ERROS RELACIONADOS A BACKUP E I/O
--
-- 3013  - Backup encerrado anormalmente
-- 3041  - Falha de backup
-- 3201  - Falha ao abrir dispositivo de backup
-- 3202  - Erro de escrita no dispositivo de backup
-- 3271  - Erro de I/O durante o backup
-- 18210 - Erro relacionado ao dispositivo de backup
-- 823   - Erro físico de I/O
-- 824   - Erro lógico de I/O
-- 825   - Leitura realizada após novas tentativas
------------------------------------------------------------

ADD EVENT sqlserver.error_reported
(
    ACTION (' + @Acoes + N')

    WHERE
    (
           [error_number] = 3013
        OR [error_number] = 3041
        OR [error_number] = 3201
        OR [error_number] = 3202
        OR [error_number] = 3271
        OR [error_number] = 18210
        OR [error_number] = 823
        OR [error_number] = 824
        OR [error_number] = 825
    )
)

------------------------------------------------------------
-- 7. CONFIGURAR O ARMAZENAMENTO DOS EVENTOS
------------------------------------------------------------

ADD TARGET package0.event_file
(
    SET
        filename = N''' +
            REPLACE(@ArquivoXE, '''', '''''') + N''',
        max_file_size = 50,
        max_rollover_files = 5
)

------------------------------------------------------------
-- 8. CONFIGURAÇÕES DE DESEMPENHO
------------------------------------------------------------

WITH
(
    MAX_MEMORY = 4096 KB,

    EVENT_RETENTION_MODE = ALLOW_SINGLE_EVENT_LOSS,

    MAX_DISPATCH_LATENCY = 5 SECONDS,

    MAX_EVENT_SIZE = 0 KB,

    MEMORY_PARTITION_MODE = NONE,

    TRACK_CAUSALITY = OFF,

    STARTUP_STATE = ON
);';

------------------------------------------------------------
-- 9. CRIAR A SESSÃO
------------------------------------------------------------

EXEC sys.sp_executesql @SQL;

------------------------------------------------------------
-- 10. INICIAR O MONITORAMENTO
------------------------------------------------------------

SET @SQL =
    N'ALTER EVENT SESSION ' +
    QUOTENAME(@NomeSessao) +
    N' ON SERVER STATE = START;';

EXEC sys.sp_executesql @SQL;

------------------------------------------------------------
-- 11. EXIBIR INFORMAÇÕES DA CONFIGURAÇÃO
------------------------------------------------------------

SELECT
    @NomeSessao AS NomeSessao,
    @ArquivoXE AS ArquivoEventos,
    'MONITORAMENTO INICIADO' AS Status;

GO
