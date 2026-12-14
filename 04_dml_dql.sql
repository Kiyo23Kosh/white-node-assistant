-- =====================================================================
-- File 04: DML (INSERT/UPDATE/DELETE) + DQL (JOIN, GROUP BY, HAVING, subquery) (D05)
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- A. DML
-- ---------------------------------------------------------------------
-- A1. INSERT
INSERT INTO anggota (kode_anggota, nama_lengkap, email)
VALUES ('AGT-005', 'Eka Saputra', 'eka.sintetis@example.com');

BEGIN
    sp_pinjam_buku('BK004-EX01', 'AGT-002', 'Sari Wulandari', 7);
END;
/

-- A2. UPDATE
UPDATE anggota SET email = 'dimas.baru.sintetis@example.com' WHERE kode_anggota = 'AGT-002';

BEGIN
    sp_kembalikan_buku('BK002-EX01');   -- mengakhiri L2, item kembali AVAILABLE
END;
/

UPDATE item_buku
   SET kondisi_fisik = 'RUSAK_BERAT', status_ketersediaan = 'NONAKTIF'
 WHERE kode_eksemplar = 'BK001-EX03';

-- A3. DELETE (hanya baris yang tidak direferensikan FK)
DELETE FROM anggota WHERE kode_anggota = 'AGT-005';
INSERT INTO kategori (nama_kategori) VALUES ('Uji Hapus');
DELETE FROM kategori WHERE nama_kategori = 'Uji Hapus';

-- Tandai pinjaman yang lewat jatuh tempo (explicit cursor)
BEGIN
    sp_update_terlambat;
END;
/
COMMIT;

-- ---------------------------------------------------------------------
-- B. DQL - 7 PERTANYAAN BISNIS
-- ---------------------------------------------------------------------
-- BQ1: Item buku apa saja yang bisa dipinjam sekarang?
SELECT ib.id_item_buku, ib.kode_eksemplar, b.judul, b.penulis,
       k.nama_kategori, ib.kondisi_fisik
  FROM item_buku ib
  JOIN buku b     ON ib.id_buku = b.id_buku
  JOIN kategori k ON b.id_kategori = k.id_kategori
 WHERE ib.status_ketersediaan = 'AVAILABLE'
 ORDER BY b.judul, ib.kode_eksemplar;

-- BQ2: Berapa eksemplar tersedia vs total per judul? (GROUP BY + HAVING: hanya judul yang ada stok)
SELECT b.id_buku, b.judul,
       COUNT(ib.id_item_buku) AS total_eksemplar,
       COUNT(CASE WHEN ib.status_ketersediaan = 'AVAILABLE' THEN 1 END) AS jumlah_available
  FROM buku b
  LEFT JOIN item_buku ib ON b.id_buku = ib.id_buku
 GROUP BY b.id_buku, b.judul
HAVING COUNT(CASE WHEN ib.status_ketersediaan = 'AVAILABLE' THEN 1 END) >= 1
 ORDER BY b.judul;

-- BQ3: Siapa anggota yang terlambat mengembalikan dan berapa hari? (JOIN 4 tabel)
SELECT a.kode_anggota, a.nama_lengkap, b.judul, ib.kode_eksemplar,
       p.tanggal_jatuh_tempo,
       TRUNC(SYSDATE) - TRUNC(p.tanggal_jatuh_tempo) AS hari_terlambat
  FROM peminjaman p
  JOIN anggota a    ON a.id_anggota = p.id_anggota
  JOIN item_buku ib ON ib.id_item_buku = p.id_item_buku
  JOIN buku b       ON b.id_buku = ib.id_buku
 WHERE p.tanggal_kembali IS NULL
   AND p.tanggal_jatuh_tempo < SYSDATE
 ORDER BY hari_terlambat DESC;

-- BQ4: 3 judul buku yang paling sering dipinjam
SELECT b.judul, COUNT(p.id_peminjaman) AS total_pinjam
  FROM peminjaman p
  JOIN item_buku ib ON ib.id_item_buku = p.id_item_buku
  JOIN buku b       ON b.id_buku = ib.id_buku
 GROUP BY b.judul
 ORDER BY total_pinjam DESC, b.judul
 FETCH FIRST 3 ROWS ONLY;

-- BQ5: Kategori mana yang dipinjam minimal 2 kali? (HAVING)
SELECT k.nama_kategori, COUNT(*) AS total_pinjam
  FROM peminjaman p
  JOIN item_buku ib ON ib.id_item_buku = p.id_item_buku
  JOIN buku b       ON b.id_buku = ib.id_buku
  JOIN kategori k   ON k.id_kategori = b.id_kategori
 GROUP BY k.nama_kategori
HAVING COUNT(*) >= 2
 ORDER BY total_pinjam DESC;

-- BQ6: Anggota mana yang belum pernah meminjam? (subquery NOT EXISTS)
SELECT a.kode_anggota, a.nama_lengkap, a.status_anggota
  FROM anggota a
 WHERE NOT EXISTS (SELECT 1 FROM peminjaman p WHERE p.id_anggota = a.id_anggota);

-- BQ7: Peminjaman yang durasinya melebihi rata-rata durasi pinjam (subquery skalar)
SELECT p.id_peminjaman, a.nama_lengkap,
       p.tanggal_kembali - p.tanggal_pinjam AS durasi_hari
  FROM peminjaman p
  JOIN anggota a ON a.id_anggota = p.id_anggota
 WHERE p.tanggal_kembali IS NOT NULL
   AND (p.tanggal_kembali - p.tanggal_pinjam) >
       (SELECT AVG(tanggal_kembali - tanggal_pinjam)
          FROM peminjaman WHERE tanggal_kembali IS NOT NULL);

-- BQ8 (tambahan): Beban kerja tiap petugas (LEFT JOIN + GROUP BY)
SELECT pt.nama_petugas, pt.jabatan, COUNT(p.id_peminjaman) AS jumlah_transaksi
  FROM petugas pt
  LEFT JOIN peminjaman p ON p.id_petugas = pt.id_petugas
 GROUP BY pt.nama_petugas, pt.jabatan
 ORDER BY jumlah_transaksi DESC;
