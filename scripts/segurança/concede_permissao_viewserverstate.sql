/*
* Concede a permissão de 'VIEW SERVER STATE'.
* Essa permissão é necessária para executar dms e as outras sys.*
*/
USE master;
GO

GRANT VIEW SERVER STATE TO [nome_do_login];
GO