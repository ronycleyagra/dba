/*
Verifica as propriedades 'xp_cmdshell','Ole Automation Procedures','show advanced options'
Por segurança, elas devem estar desabilitadas
*/
SELECT
    name AS Configuracao,
    value AS ValorConfigurado,
    value_in_use AS ValorEmUso,
    CASE
        WHEN value_in_use = 1 THEN 'HABILITADO'
        ELSE 'DESABILITADO'
    END AS Status
FROM
    sys.configurations
WHERE
    name IN (
        'xp_cmdshell',
        'Ole Automation Procedures',
        'show advanced options'
    )
ORDER BY
    name;