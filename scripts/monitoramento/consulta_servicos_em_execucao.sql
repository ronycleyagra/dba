SELECT
    servicename,
    startup_type_desc,
    status_desc,
    last_startup_time,
    service_account,
    process_id
FROM sys.dm_server_services;