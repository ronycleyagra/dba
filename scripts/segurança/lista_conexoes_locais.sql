/*
Lista conexões locais
*/
SELECT
    S.session_id,
    S.login_name,
    S.original_login_name,
    S.host_name,
    S.program_name,
    S.host_process_id AS PID_CLIENTE,
    S.client_interface_name,
    S.login_time,
    S.status,
    C.net_transport,
    C.client_net_address,
    C.auth_scheme,
    DB_NAME(S.database_id) AS BANCO_DADOS
FROM 
    sys.dm_exec_sessions S
    INNER JOIN sys.dm_exec_connections C ON S.session_id = C.session_id
WHERE 
    S.is_user_process = 1
    AND
    (
        C.net_transport = 'Shared memory'
        OR C.client_net_address = '<local machine>'
        OR S.program_name LIKE '%Management Studio%'
    )
ORDER BY 
    S.login_time DESC;