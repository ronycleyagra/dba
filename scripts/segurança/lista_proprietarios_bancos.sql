/*
Script que lista os proprietários de todos os bancos da instância
*/
USE master;
GO

SELECT
    D.name AS BancoDeDados,
    SUSER_SNAME(D.owner_sid) AS Proprietario,
    D.state_desc AS Status,
    D.recovery_model_desc AS ModeloRecuperacao,
    D.create_date AS DataCriacao
FROM
    sys.databases D
ORDER BY
    D.name;