/*
Consulta os arquivos VLF (Virtual Log Files) de uma base de dados específica no SQL Server. 
A consulta retorna informações sobre o número total de VLFs, o número de VLFs ativos, o tamanho total do log em MB, 
o tamanho do log ativo em MB e a razão pela qual a truncagem do log está sendo retida.
*/
SELECT
    total_vlf_count,
    active_vlf_count,
    total_log_size_mb,
    active_log_size_mb,
    log_truncation_holdup_reason
FROM sys.dm_db_log_stats(DB_ID('MinhaBase'));