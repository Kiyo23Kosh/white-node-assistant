-- =====================================================================
-- File 03: SEED DATA SINTETIS (D04) - semua nama/email fiktif
-- Bergantung pada 01_ddl.sql dan 02_plsql.sql (trigger mengatur status item).
-- =====================================================================
INSERT INTO kategori (nama_kategori) VALUES ('Basis Data');
INSERT INTO kategori (nama_kategori) VALUES ('Pemrograman');
INSERT INTO kategori (nama_kategori) VALUES ('Jaringan');

INSERT INTO buku (id_kategori, judul, penulis, penerbit, tahun_terbit, isbn)
VALUES ((SELECT id_kategori FROM kategori WHERE nama_kategori='Basis Data'),
        'Database System Concepts', 'Abraham Silberschatz', 'McGraw-Hill', 2020, '978-0078022159');
INSERT INTO buku (id_kategori, judul, penulis, penerbit, tahun_terbit, isbn)
VALUES ((SELECT id_kategori FROM kategori WHERE nama_kategori='Pemrograman'),
        'Clean Code', 'Robert C. Martin', 'Prentice Hall', 2008, '978-0132350884');
INSERT INTO buku (id_kategori, judul, penulis, penerbit, tahun_terbit, isbn)
VALUES ((SELECT id_kategori FROM kategori WHERE nama_kategori='Basis Data'),
        'Fundamentals of Database Systems', 'Ramez Elmasri', 'Pearson', 2016, '978-0133970777');
INSERT INTO buku (id_kategori, judul, penulis, penerbit, tahun_terbit, isbn)
VALUES ((SELECT id_kategori FROM kategori WHERE nama_kategori='Jaringan'),
        'Computer Networking: A Top-Down Approach', 'James Kurose', 'Pearson', 2021, '978-0136681557');
INSERT INTO buku (id_kategori, judul, penulis, penerbit, tahun_terbit, isbn)
VALUES ((SELECT id_kategori FROM kategori WHERE nama_kategori='Pemrograman'),
        'Design Patterns', 'Erich Gamma', 'Addison-Wesley', 1994, '978-0201633610');

-- Eksemplar: buku 1 = 3, buku 2 = 2, buku 3 = 2, buku 4 = 1, buku 5 = 0 (belum ada eksemplar)
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK001-EX01', 'BAIK', 'AVAILABLE' FROM buku WHERE isbn='978-0078022159';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK001-EX02', 'BAIK', 'AVAILABLE' FROM buku WHERE isbn='978-0078022159';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK001-EX03', 'RUSAK_RINGAN', 'AVAILABLE' FROM buku WHERE isbn='978-0078022159';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK002-EX01', 'BAIK', 'AVAILABLE' FROM buku WHERE isbn='978-0132350884';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK002-EX02', 'BAIK', 'AVAILABLE' FROM buku WHERE isbn='978-0132350884';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK003-EX01', 'BAIK', 'AVAILABLE' FROM buku WHERE isbn='978-0133970777';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK003-EX02', 'RUSAK_BERAT', 'NONAKTIF' FROM buku WHERE isbn='978-0133970777';
INSERT INTO item_buku (id_buku, kode_eksemplar, kondisi_fisik, status_ketersediaan)
SELECT id_buku, 'BK004-EX01', 'BAIK', 'AVAILABLE' FROM buku WHERE isbn='978-0136681557';

INSERT INTO anggota (kode_anggota, nama_lengkap, email, status_anggota)
VALUES ('AGT-001', 'Rina Kusuma',   'rina.sintetis@example.com',  'AKTIF');
INSERT INTO anggota (kode_anggota, nama_lengkap, email, status_anggota)
VALUES ('AGT-002', 'Dimas Pratama', 'dimas.sintetis@example.com', 'AKTIF');
INSERT INTO anggota (kode_anggota, nama_lengkap, email, status_anggota)
VALUES ('AGT-003', 'Budi Santoso',  'budi.sintetis@example.com',  'DIBLOKIR');
INSERT INTO anggota (kode_anggota, nama_lengkap, email, status_anggota)
VALUES ('AGT-004', 'Citra Lestari', 'citra.sintetis@example.com', 'AKTIF');

INSERT INTO petugas (nama_petugas, jabatan) VALUES ('Sari Wulandari', 'PUSTAKAWAN');
INSERT INTO petugas (nama_petugas, jabatan) VALUES ('Hendra Gunawan', 'KEPALA_PERPUSTAKAAN');

-- Riwayat peminjaman (trigger otomatis mengubah item menjadi DIPINJAM)
-- L1: aktif & sudah lewat jatuh tempo
INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK001-EX01'),
        (SELECT id_anggota FROM anggota WHERE kode_anggota='AGT-001'),
        (SELECT id_petugas FROM petugas WHERE nama_petugas='Sari Wulandari'),
        TRUNC(SYSDATE)-20, TRUNC(SYSDATE)-6);
-- L2: aktif, belum jatuh tempo
INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK002-EX01'),
        (SELECT id_anggota FROM anggota WHERE kode_anggota='AGT-002'),
        (SELECT id_petugas FROM petugas WHERE nama_petugas='Sari Wulandari'),
        TRUNC(SYSDATE)-3, TRUNC(SYSDATE)+4);
-- L3: sudah dikembalikan
INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK001-EX02'),
        (SELECT id_anggota FROM anggota WHERE kode_anggota='AGT-001'),
        (SELECT id_petugas FROM petugas WHERE nama_petugas='Sari Wulandari'),
        TRUNC(SYSDATE)-30, TRUNC(SYSDATE)-16);
-- L4: aktif
INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK003-EX01'),
        (SELECT id_anggota FROM anggota WHERE kode_anggota='AGT-004'),
        (SELECT id_petugas FROM petugas WHERE nama_petugas='Hendra Gunawan'),
        TRUNC(SYSDATE)-10, TRUNC(SYSDATE)+4);
-- L5: sudah dikembalikan
INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK002-EX02'),
        (SELECT id_anggota FROM anggota WHERE kode_anggota='AGT-004'),
        (SELECT id_petugas FROM petugas WHERE nama_petugas='Hendra Gunawan'),
        TRUNC(SYSDATE)-45, TRUNC(SYSDATE)-31);

-- Pengembalian L3 & L5 (trigger -> status DIKEMBALIKAN, item -> AVAILABLE)
UPDATE peminjaman SET tanggal_kembali = TRUNC(SYSDATE)-18
 WHERE id_item_buku = (SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK001-EX02')
   AND tanggal_kembali IS NULL;
UPDATE peminjaman SET tanggal_kembali = TRUNC(SYSDATE)-33
 WHERE id_item_buku = (SELECT id_item_buku FROM item_buku WHERE kode_eksemplar='BK002-EX02')
   AND tanggal_kembali IS NULL;

COMMIT;
