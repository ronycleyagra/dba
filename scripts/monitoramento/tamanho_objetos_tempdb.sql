/**
* Script qeue lista o tamanho total dos objetos usados na base tempdb
*/
USE tempdb;
GO

SELECT
    SUM(total_page_count) / 128.0
        AS TOTAL_MB,

    SUM(unallocated_extent_page_count) / 128.0
        AS LIVRE_MB,

    SUM(user_object_reserved_page_count) / 128.0
        AS OBJETOS_USUARIO_MB,

    SUM(internal_object_reserved_page_count) / 128.0
        AS OBJETOS_INTERNOS_MB,

    SUM(version_store_reserved_page_count) / 128.0
        AS VERSION_STORE_MB

FROM sys.dm_db_file_space_usage;