/**
* Lista as consultas que estão sendo executadas no momento, com informações de origem e dos objetos da tempdb
*/
use tempdb;
WITH Tarefas AS (
    SELECT session_id,
        SUM(internal_objects_alloc_page_count - internal_objects_dealloc_page_count) AS PaginasInternas,
        SUM(user_objects_alloc_page_count - user_objects_dealloc_page_count) AS PaginasUsuario
    FROM sys.dm_db_task_space_usage GROUP BY session_id
), Consumo AS (
    SELECT s.session_id,
        s.internal_objects_alloc_page_count - s.internal_objects_dealloc_page_count + COALESCE(t.PaginasInternas,0) AS PaginasInternas,
        s.user_objects_alloc_page_count - s.user_objects_dealloc_page_count + COALESCE(t.PaginasUsuario,0) AS PaginasUsuario
    FROM sys.dm_db_session_space_usage s 
    LEFT JOIN Tarefas t ON t.session_id=s.session_id
)
SELECT 
    s.session_id AS SPID, 
    s.login_name AS LOGIN, 
    s.host_name AS HOST, 
    cn.client_net_address AS IP_ORIGEM,
    s.program_name AS APLICACAO,
    DB_NAME(COALESCE(r.database_id,s.database_id)) AS BASE_DADOS,
    s.status AS STATUS_SESSAO, r.status AS STATUS_REQUISICAO, r.command AS COMANDO,
    CAST(c.PaginasInternas/128.0 AS DECIMAL(19,2)) AS OBJETOS_INTERNOS_MB,
    CAST(c.PaginasUsuario/128.0 AS DECIMAL(19,2)) AS OBJETOS_USUARIO_MB,
    CAST((c.PaginasInternas+c.PaginasUsuario)/128.0 AS DECIMAL(19,2)) AS TOTAL_MB,
    CAST((c.PaginasInternas+c.PaginasUsuario)/131072.0 AS DECIMAL(19,2)) AS TOTAL_GB,
    r.cpu_time AS CPU_MS, 
    r.total_elapsed_time/1000.0 AS TEMPO_SEGUNDOS,
    r.logical_reads AS LEITURAS_LOGICAS,
    r.wait_type AS TIPO_ESPERA,
    r.wait_time AS TEMPO_ESPERA_MS, 
    r.blocking_session_id AS SPID_BLOQUEADOR, 
    txt.text AS CONSULTA_SQL
FROM 
    Consumo c JOIN sys.dm_exec_sessions s ON s.session_id=c.session_id
    OUTER APPLY (SELECT TOP (1) * FROM sys.dm_exec_requests WHERE session_id=s.session_id ORDER BY request_id) r
    OUTER APPLY (SELECT TOP (1) most_recent_sql_handle,client_net_address FROM sys.dm_exec_connections WHERE session_id = s.session_id ORDER BY connect_time DESC) cn
    OUTER APPLY sys.dm_exec_sql_text(COALESCE(r.sql_handle,cn.most_recent_sql_handle)) txt
WHERE 
    s.is_user_process=1 
    AND s.session_id<>@@SPID 
    AND (c.PaginasInternas+c.PaginasUsuario)>0
ORDER BY 
    TOTAL_MB DESC;
