/*
* Lista as permissões de um usuário nas tabelas informadas
*/
SELECT
    DP.name AS Usuario,
    SCHEMA_NAME(O.schema_id) AS Esquema,
    O.name AS Objeto,
    P.permission_name AS Permissao,
    P.state_desc AS Estado
FROM 
    sys.database_permissions P
    INNER JOIN sys.database_principals DP ON DP.principal_id = P.grantee_principal_id
    INNER JOIN sys.objects O ON O.object_id = P.major_id
WHERE 
    DP.name = [login]
    AND P.class = 1
    AND O.name IN ([tabelas]);
