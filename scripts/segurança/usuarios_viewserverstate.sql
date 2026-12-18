/*
* Lista os usuários com a permissão de 'VIEW SERVER STATE'.
* Essa permissão é necessária para executar dms e as outras sys.*
*/
SELECT
    SP.name AS LOGIN,
    SP.type_desc AS TIPO_LOGIN,
    P.permission_name AS PERMISSAO,
    P.state_desc AS ESTADO
FROM 
    sys.server_permissions P
    INNER JOIN sys.server_principals SP ON SP.principal_id = P.grantee_principal_id
WHERE
    P.permission_name = 'VIEW SERVER STATE'
ORDER BY
    SP.name;