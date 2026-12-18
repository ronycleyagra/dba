/**
* Script qeue lista as conexões abertas no momento
*/
SELECT
    s.session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    DB_NAME(r.database_id) AS database_name,
    c.client_net_address,
    r.status,
    r.command,
    r.cpu_time,
    r.total_elapsed_time / 1000 AS elapsed_seconds,
    r.reads,
    r.writes,
    r.logical_reads,
    r.wait_type,
    r.wait_time,
    r.blocking_session_id,
    t.text AS sql_text
FROM sys.dm_exec_requests r
JOIN sys.dm_exec_sessions s
    ON r.session_id = s.session_id
LEFT JOIN sys.dm_exec_connections c
    ON r.session_id = c.session_id
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE s.is_user_process = 1
ORDER BY r.total_elapsed_time DESC;

---------------
SELECT
    session_id,
    login_name,
    host_name,
    program_name,
    login_time,
    status
FROM sys.dm_exec_sessions
WHERE is_user_process = 1
ORDER BY login_time DESC;

------------------

EXEC sp_who2;