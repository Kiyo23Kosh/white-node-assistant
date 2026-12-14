-- =====================================================================
-- File 05: TRANSAKSI (COMMIT, ROLLBACK, SAVEPOINT) dan VIEW (D06)
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- A. TRANSAKSI
-- ---------------------------------------------------------------------
-- SEBELUM: kedua eksemplar Clean Code harus AVAILABLE
SELECT kode_eksemplar, status_ketersediaan FROM item_buku
 WHERE kode_eksemplar IN ('BK002-EX01','BK002-EX02') ORDER BY kode_eksemplar;

SAVEPOINT sp_awal;

BEGIN sp_pinjam_buku('BK002-EX01', 'AGT-001', 'Sari Wulandari', 7); END;
/
SAVEPOINT sp_setelah_pinjam_1;

BEGIN sp_pinjam_buku('BK002-EX02', 'AGT-001', 'Sari Wulandari', 7); END;
/
-- SESUDAH 2 peminjaman: keduanya DIPINJAM
SELECT kode_eksemplar, status_ketersediaan FROM item_buku
 WHERE kode_eksemplar IN ('BK002-EX01','BK002-EX02') ORDER BY kode_eksemplar;

ROLLBACK TO SAVEPOINT sp_setelah_pinjam_1;
-- SESUDAH rollback parsial: EX01 DIPINJAM, EX02 kembali AVAILABLE
SELECT kode_eksemplar, status_ketersediaan FROM item_buku
 WHERE kode_eksemplar IN ('BK002-EX01','BK002-EX02') ORDER BY kode_eksemplar;

COMMIT;   -- peminjaman EX01 menjadi permanen

-- ROLLBACK penuh: ubah status anggota lalu batalkan
SELECT kode_anggota, status_anggota FROM anggota WHERE kode_anggota = 'AGT-004';  -- AKTIF
UPDATE anggota SET status_anggota = 'DIBLOKIR' WHERE kode_anggota = 'AGT-004';
SELECT kode_anggota, status_anggota FROM anggota WHERE kode_anggota = 'AGT-004';  -- DIBLOKIR
ROLLBACK;
SELECT kode_anggota, status_anggota FROM anggota WHERE kode_anggota = 'AGT-004';  -- AKTIF lagi

-- ---------------------------------------------------------------------
-- B. VIEW
-- ---------------------------------------------------------------------
-- B1. Join view, WITH READ ONLY
CREATE OR REPLACE VIEW v_item_tersedia AS
SELECT ib.id_item_buku, ib.kode_eksemplar, b.judul, b.penulis,
       k.nama_kategori, ib.kondisi_fisik
  FROM item_buku ib
  JOIN buku b     ON ib.id_buku = b.id_buku
  JOIN kategori k ON b.id_kategori = k.id_kategori
 WHERE ib.status_ketersediaan = 'AVAILABLE'
WITH READ ONLY;

-- B2. Simple view (updatable) + WITH CHECK OPTION
CREATE OR REPLACE VIEW v_anggota_aktif AS
SELECT id_anggota, kode_anggota, nama_lengkap, email, status_anggota
  FROM anggota
 WHERE status_anggota = 'AKTIF'
WITH CHECK OPTION CONSTRAINT ck_v_anggota_aktif;

-- B3. Aggregate view (tidak updatable)
CREATE OR REPLACE VIEW v_ringkasan_buku AS
SELECT b.id_buku, b.judul,
       COUNT(ib.id_item_buku) AS total_eksemplar,
       COUNT(CASE WHEN ib.status_ketersediaan = 'AVAILABLE' THEN 1 END) AS jumlah_available
  FROM buku b
  LEFT JOIN item_buku ib ON ib.id_buku = b.id_buku
 GROUP BY b.id_buku, b.judul;

-- B4. Join view laporan peminjaman, WITH READ ONLY
CREATE OR REPLACE VIEW v_peminjaman_detail AS
SELECT p.id_peminjaman, a.kode_anggota, a.nama_lengkap, b.judul, ib.kode_eksemplar,
       p.tanggal_pinjam, p.tanggal_jatuh_tempo, p.tanggal_kembali, p.status_transaksi
  FROM peminjaman p
  JOIN anggota a    ON a.id_anggota = p.id_anggota
  JOIN item_buku ib ON ib.id_item_buku = p.id_item_buku
  JOIN buku b       ON b.id_buku = ib.id_buku
WITH READ ONLY;

SELECT * FROM v_item_tersedia;
SELECT * FROM v_ringkasan_buku ORDER BY judul;
SELECT * FROM v_peminjaman_detail ORDER BY id_peminjaman;

-- B5. Uji DML lewat VIEW
-- (a) VALID: update lewat simple view
UPDATE v_anggota_aktif SET nama_lengkap = 'Rina Kusuma Putri' WHERE kode_anggota = 'AGT-001';
SELECT kode_anggota, nama_lengkap FROM anggota WHERE kode_anggota = 'AGT-001';
ROLLBACK;

-- (b) NEGATIF: WITH CHECK OPTION menolak baris di luar filter (ORA-01402)
-- INSERT INTO v_anggota_aktif (kode_anggota, nama_lengkap, email, status_anggota)
-- VALUES ('AGT-X', 'Uji Tolak', 'x.sintetis@example.com', 'DIBLOKIR');

-- (c) NEGATIF: WITH READ ONLY menolak DML (ORA-42399)
-- UPDATE v_item_tersedia SET kondisi_fisik = 'BAIK';

-- (d) NEGATIF: aggregate view tidak boleh di-DML (ORA-01732)
-- DELETE FROM v_ringkasan_buku;

-- B6. DROP VIEW
CREATE OR REPLACE VIEW v_sementara AS SELECT * FROM kategori;
DROP VIEW v_sementara;
