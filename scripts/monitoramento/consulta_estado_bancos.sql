SELECT
    name AS BancoDados,
    state_desc AS Estado,
    user_access_desc AS ModoAcesso,
    is_read_only AS SomenteLeitura
FROM sys.databases
ORDER BY name;
