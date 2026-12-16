/**
* Script para atachar base de dados
*/
USE master;
GO

CREATE DATABASE MinhaBase
ON
(
    FILENAME = 'F:\DATA\MinhaBase.mdf'
),
(
    FILENAME = 'F:\DATA\MinhaBase_log.ldf'
)
FOR ATTACH;
GO