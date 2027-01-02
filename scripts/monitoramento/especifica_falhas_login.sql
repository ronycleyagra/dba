/*
Lê o arquivo de auditoria e diferencia falhas de autenticação de falhas de comunicação.
*/
SELECT
    event_time AS DATA_HORA_UTC,
    client_ip AS IP_CLIENTE,
    server_principal_name AS LOGIN_NAME,
    application_name AS PROGRAMA_FONTE,

    CASE
        WHEN statement LIKE '%0x2746%'
            THEN 'CONEXAO TCP INTERROMPIDA'

        WHEN statement LIKE '%Network error%'
            THEN 'FALHA DE REDE'

        WHEN statement LIKE '%Password did not match%'
            THEN 'SENHA INCORRETA'

        WHEN statement LIKE '%Could not find a login%'
            THEN 'LOGIN INEXISTENTE'

        WHEN statement LIKE '%Login is disabled%'
            THEN 'LOGIN DESABILITADO'

        WHEN statement LIKE '%Login failed%'
            THEN 'FALHA DE AUTENTICACAO'

        ELSE 'OUTRAS FALHAS'

    END AS TIPO_FALHA,

    statement AS MENSAGEM

FROM sys.fn_get_audit_file
(
    'X:\SQLAudit\*.sqlaudit',
    DEFAULT,
    DEFAULT
)
WHERE action_id = 'LGIF'
ORDER BY event_time DESC;