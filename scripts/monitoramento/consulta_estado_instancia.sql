SELECT
    SERVERPROPERTY('ServerName') AS Servidor,
    SERVERPROPERTY('IsSingleUser') AS IsSingleUser,
    SERVERPROPERTY('IsIntegratedSecurityOnly') AS AutenticacaoWindows,
    SERVERPROPERTY('Edition') AS Edicao,
    SERVERPROPERTY('ProductVersion') AS Versao;