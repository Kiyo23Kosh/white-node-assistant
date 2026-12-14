-- Jalankan dari folder ini memakai SQL Developer (Run Script F5) atau SQLcl/SQL*Plus.
-- Oracle FreeSQL tidak mendukung '@': jalankan file 01..07 satu per satu sesuai urutan.
SET SERVEROUTPUT ON SIZE UNLIMITED
@01_ddl.sql
@02_plsql.sql
@03_seed.sql
@04_dml_dql.sql
@05_transaksi_view.sql
@06_optimasi_keamanan.sql
@07_tests.sql
