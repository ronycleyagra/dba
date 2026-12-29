/*
Script que retorna o histórico de backups realizados para um banco de dados específico, 
incluindo informações sobre o tipo de backup, datas de início e término, LSNs (Log Sequence Numbers) e o caminho físico do arquivo de backup.
*/
SELECT
    BS.database_name AS BancoDados,
    CASE BS.type
        WHEN 'D' THEN 'FULL'
        WHEN 'I' THEN 'DIFFERENTIAL'
        WHEN 'L' THEN 'LOG'
        ELSE BS.type
    END AS TipoBackup,
    BS.backup_start_date,
    BS.backup_finish_date,
    BS.first_lsn,
    BS.last_lsn,
    BS.checkpoint_lsn,
    BS.database_backup_lsn,
    BS.is_copy_only,
    BMF.physical_device_name
FROM 
    msdb.dbo.backupset BS
INNER JOIN msdb.dbo.backupmediafamily BMF ON BMF.media_set_id = BS.media_set_id
WHERE 
    BS.database_name = 'MinhaBase'
ORDER BY BS.backup_start_date DESC;