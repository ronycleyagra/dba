/*
* Retorna os processos bloqueados no SQL Server, com informações detalhadas sobre cada processo, incluindo tempo de espera, banco de dados, computador, usuário Windows, login SQL, aplicação, interface do cliente, quantidade de transações abertas, tipo de comando, último T-SQL executado e instrução T-SQL.
* A DMV sys.dm_exec_query_memory_grants é apropriada para investigar consultas que estão aguardando concessão de memória. A condição "MG.grant_time IS NULL" identifica exclusivamente as consultas que ainda aguardam concessão de memória, indicando que a consulta está aguardando memória para execução.
* Contribuição do professor Landry Dualibe
*/
SELECT 
    spid as SPID, blocked, 
    waittime/1000 as TempoEspera_Seg, 
    blocked as SPID_Blocking,
    db_name(sp.dbid) Banco,
    isnull(hostname,'N/A') Computador,
    case 
        when sp.nt_domain is null or sp.nt_domain = '' then 'N/A' 
        else rtrim(sp.nt_domain) + '/' + nt_username 
    end as UsuarioWindows, 
    loginame as LoginSQL, 
    s.program_name as Aplicacao, 
    s.client_interface_name as AppInterface,
    open_tran as QtdTransacoes, 
    cmd as TipoComando, 
    last_batch as UltimoTSQL,
    qt.text as InstrucaoTSQL, 
    'N' as Email,
    qt.encrypted
FROM 
    sys.sysprocesses sp 
    LEFT JOIN sys.dm_exec_sessions s ON s.session_id = sp.spid
    OUTER APPLY sys.dm_exec_sql_text(sp.sql_handle) AS qt
WHERE spid > 50
