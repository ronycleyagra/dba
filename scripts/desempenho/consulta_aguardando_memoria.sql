/*
* A DMV sys.dm_os_schedulers é apropriada para investigar schedulers, workers e pressão de CPU.
* A condição "MG.grant_time IS NULL" identifica exclusivamente as consultas que ainda aguardam concessão de memória, acrescente a condição
* A consulta nessa condição gera um wAIT do tipo RESOURCE_SEMAPHORE, indicando que a consulta está aguardando memória para execução.
*/
SELECT
    MG.session_id,
    MG.requested_memory_kb / 1024.0 AS MemoriaSolicitada_MB,
    MG.granted_memory_kb / 1024.0 AS MemoriaConcedida_MB,
    MG.used_memory_kb / 1024.0 AS MemoriaUtilizada_MB,
    MG.wait_time_ms,
    MG.request_time,
    MG.grant_time,
    ST.text AS ConsultaSQL
FROM sys.dm_exec_query_memory_grants MG
OUTER APPLY sys.dm_exec_sql_text(MG.sql_handle) ST
ORDER BY MG.requested_memory_kb DESC;
WHERE MG.grant_time IS NULL