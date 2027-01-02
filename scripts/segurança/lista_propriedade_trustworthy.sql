/*
Lista o status da propriedade trustworthy da cada banco de dados
Sobre a propriedade trustworthy:
https://learn.microsoft.com/pt-br/sql/relational-databases/security/trustworthy-database-property?utm_source=chatgpt.com
*/
SELECT
    D.name AS BancoDeDados,
    SUSER_SNAME(D.owner_sid) AS Proprietario,
    CASE
        WHEN D.is_trustworthy_on = 1 THEN 'ON'
        ELSE 'OFF'
    END AS Trustworthy
FROM
    sys.databases D
ORDER BY
    D.name;