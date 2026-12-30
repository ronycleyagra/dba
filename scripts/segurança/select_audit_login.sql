/*
Select dos logins registrados na auditoria
*/
SELECT
    CONVERT(
        DATETIME2(3),
        event_time AT TIME ZONE 'UTC'
                   AT TIME ZONE 'E. South America Standard Time'
    ) AS DATA_HORA,

    client_ip             AS IP_CLIENTE,
    server_principal_name AS LOGIN_NAME,
    application_name      AS PROGRAMA_FONTE,
    host_name             AS HOST_NAME,
    database_name         AS BANCO_DADOS,
    session_id            AS SESSION_ID,
    server_instance_name  AS INSTANCIA,
    CASE
        WHEN succeeded = 1 THEN 'SUCESSO'
        ELSE 'FALHA'
    END AS STATUS_LOGIN,
    statement             AS MENSAGEM
FROM 
    sys.fn_get_audit_file
    (
        'X:\Audit\*.sqlaudit',
        DEFAULT,
        DEFAULT
    )
WHERE 
    client_ip != 'Unknown'
ORDER BY 
    event_time DESC;

