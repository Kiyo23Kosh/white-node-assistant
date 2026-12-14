-- =====================================================================
-- File 06: OPTIMASI (index + EXPLAIN PLAN) dan KEAMANAN (D07)
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- A. DATA UJI BESAR (sintetis, 20.000 baris riwayat tahun 2019-2020)
--    Trigger dimatikan sementara HANYA untuk bulk load riwayat yang sudah
--    dikembalikan, lalu dinyalakan lagi. Baris ini dihapus di akhir bagian B.
-- ---------------------------------------------------------------------
ALTER TRIGGER trg_peminjaman_status_item DISABLE;

INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas,
                        tanggal_pinjam, tanggal_jatuh_tempo, tanggal_kembali, status_transaksi)
SELECT i.id_item_buku, a.id_anggota, p.id_petugas,
       d.tgl, d.tgl + 14, d.tgl + 10, 'DIKEMBALIKAN'
  FROM (SELECT LEVEL AS lv, DATE '2019-01-01' + MOD(LEVEL, 700) AS tgl
          FROM dual CONNECT BY LEVEL <= 20000) d
  JOIN (SELECT id_item_buku, ROW_NUMBER() OVER (ORDER BY id_item_buku) AS rn,
               COUNT(*) OVER () AS cnt FROM item_buku) i ON i.rn = MOD(d.lv, i.cnt) + 1
  JOIN (SELECT id_anggota, ROW_NUMBER() OVER (ORDER BY id_anggota) AS rn,
               COUNT(*) OVER () AS cnt FROM anggota) a ON a.rn = MOD(d.lv, a.cnt) + 1
  JOIN (SELECT id_petugas, ROW_NUMBER() OVER (ORDER BY id_petugas) AS rn,
               COUNT(*) OVER () AS cnt FROM petugas) p ON p.rn = MOD(d.lv, p.cnt) + 1;
COMMIT;

ALTER TRIGGER trg_peminjaman_status_item ENABLE;

BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'PEMINJAMAN');
END;
/

-- ---------------------------------------------------------------------
-- B. EXPLAIN PLAN SEBELUM vs SESUDAH INDEX
--    Query: peminjaman yang jatuh tempo dalam rentang -30..+7 hari dari hari ini
-- ---------------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q_SEBELUM' FOR
SELECT id_peminjaman, id_anggota, tanggal_jatuh_tempo, status_transaksi
  FROM peminjaman
 WHERE tanggal_jatuh_tempo BETWEEN TRUNC(SYSDATE) - 30 AND TRUNC(SYSDATE) + 7;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q_SEBELUM', 'BASIC +COST +ROWS'));
-- Harapan: TABLE ACCESS FULL pada PEMINJAMAN

CREATE INDEX idx_pinjam_tempo ON peminjaman (tanggal_jatuh_tempo);

BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'PEMINJAMAN', cascade => TRUE);
END;
/

EXPLAIN PLAN SET STATEMENT_ID = 'Q_SESUDAH' FOR
SELECT id_peminjaman, id_anggota, tanggal_jatuh_tempo, status_transaksi
  FROM peminjaman
 WHERE tanggal_jatuh_tempo BETWEEN TRUNC(SYSDATE) - 30 AND TRUNC(SYSDATE) + 7;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q_SESUDAH', 'BASIC +COST +ROWS'));
-- Harapan: INDEX RANGE SCAN IDX_PINJAM_TEMPO + TABLE ACCESS BY INDEX ROWID, cost lebih rendah

-- Index pendukung FK untuk join/pencarian pinjaman aktif per item & per anggota
CREATE INDEX idx_pinjam_item    ON peminjaman (id_item_buku, tanggal_kembali);
CREATE INDEX idx_pinjam_anggota ON peminjaman (id_anggota);

-- Bersihkan data uji besar
DELETE FROM peminjaman WHERE tanggal_pinjam < DATE '2021-01-01';
COMMIT;
BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'PEMINJAMAN', cascade => TRUE);
END;
/

-- ---------------------------------------------------------------------
-- C. KEAMANAN / PRIVILEGE (disesuaikan dengan hak akses yang tersedia)
--    Jika akun tidak punya CREATE ROLE (mis. Oracle FreeSQL), pesan akan dicetak.
-- ---------------------------------------------------------------------
DECLARE
    PROCEDURE jalankan(p_sql VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_sql;
        DBMS_OUTPUT.PUT_LINE('OK    : ' || p_sql);
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('GAGAL : ' || p_sql || ' -> ' || SQLERRM);
    END;
BEGIN
    jalankan('CREATE ROLE role_anggota');
    jalankan('CREATE ROLE role_petugas');
    -- Anggota hanya boleh melihat katalog yang tersedia
    jalankan('GRANT SELECT ON v_item_tersedia TO role_anggota');
    -- Petugas: kelola transaksi lewat procedure + baca laporan, tanpa akses tulis langsung ke master
    jalankan('GRANT EXECUTE ON sp_pinjam_buku TO role_petugas');
    jalankan('GRANT EXECUTE ON sp_kembalikan_buku TO role_petugas');
    jalankan('GRANT SELECT ON v_peminjaman_detail TO role_petugas');
    jalankan('GRANT SELECT ON v_item_tersedia TO role_petugas');
END;
/
-- Uji manual (butuh akun kedua): login sebagai user yang diberi role_anggota lalu
--   SELECT * FROM <skema>.v_item_tersedia;        -- berhasil
--   SELECT * FROM <skema>.anggota;                -- ORA-00942 (ditolak)
--   DELETE FROM <skema>.peminjaman;               -- ORA-00942 (ditolak)
