/**
Script que lista os usuários sysadmin
*/
SELECT
    SP.name AS LOGIN,
    SP.type_desc AS TIPO_LOGIN,
    SR.name AS ROLE_SERVIDOR,
    CASE
        WHEN SP.is_disabled = 1 THEN 'Desabilitado'
        ELSE 'Habilitado'
    END AS STATUS_LOGIN,
    SP.create_date AS DATA_CRIACAO,
    SP.modify_date AS DATA_ALTERACAO,
    SP.default_database_name AS BASE_PADRAO
FROM sys.server_role_members AS SRM
    INNER JOIN sys.server_principals AS SR ON SR.principal_id = SRM.role_principal_id
    INNER JOIN sys.server_principals AS SP ON SP.principal_id = SRM.member_principal_id
WHERE 
    SR.name = 'sysadmin'
ORDER BY 
    SP.name;