-- =====================================================================
-- File 07: TEST CASE POSITIF & NEGATIF (D08)
-- Semua perubahan di-ROLLBACK di akhir (skenario pemulihan data uji).
-- Format output: ID | deskripsi | expected | actual | PASS/FAIL
-- expected = 0 berarti pernyataan harus berhasil; selain itu = SQLCODE yang diharapkan.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_aktif_sebelum NUMBER;
    v_aktif_sesudah NUMBER;

    PROCEDURE uji (p_id VARCHAR2, p_desc VARCHAR2, p_sql VARCHAR2, p_expect NUMBER) IS
        v_actual NUMBER := 0;
    BEGIN
        BEGIN
            EXECUTE IMMEDIATE p_sql;
        EXCEPTION WHEN OTHERS THEN
            v_actual := SQLCODE;
        END;
        DBMS_OUTPUT.PUT_LINE(p_id || ' | ' || p_desc || ' | expected=' || p_expect
            || ' | actual=' || v_actual || ' | '
            || CASE WHEN v_actual = p_expect THEN 'PASS' ELSE 'FAIL' END);
    END uji;

    PROCEDURE cek (p_id VARCHAR2, p_desc VARCHAR2, p_sql VARCHAR2, p_expect VARCHAR2) IS
        v_val VARCHAR2(200);
    BEGIN
        EXECUTE IMMEDIATE p_sql INTO v_val;
        DBMS_OUTPUT.PUT_LINE(p_id || ' | ' || p_desc || ' | expected=' || p_expect
            || ' | actual=' || v_val || ' | '
            || CASE WHEN v_val = p_expect THEN 'PASS' ELSE 'FAIL' END);
    END cek;
BEGIN
    SELECT COUNT(*) INTO v_aktif_sebelum FROM peminjaman WHERE tanggal_kembali IS NULL;

    -- ---- Constraint & relasi (negatif) ----
    uji('TC-01', 'NOT NULL: judul buku kosong',
        q'[INSERT INTO buku (id_kategori, judul, penulis) VALUES ((SELECT MIN(id_kategori) FROM kategori), NULL, 'X')]', -1400);
    uji('TC-02', 'UNIQUE: kode_anggota duplikat',
        q'[INSERT INTO anggota (kode_anggota, nama_lengkap, email) VALUES ('AGT-001', 'Dup', 'dup1.sintetis@example.com')]', -1);
    uji('TC-03', 'UNIQUE: ISBN duplikat',
        q'[INSERT INTO buku (id_kategori, judul, penulis, isbn) VALUES ((SELECT MIN(id_kategori) FROM kategori), 'Dup', 'X', '978-0078022159')]', -1);
    uji('TC-04', 'CHECK: tahun_terbit 1800',
        q'[INSERT INTO buku (id_kategori, judul, penulis, tahun_terbit) VALUES ((SELECT MIN(id_kategori) FROM kategori), 'Lama', 'X', 1800)]', -2290);
    uji('TC-05', 'CHECK: kondisi_fisik tidak valid',
        q'[UPDATE item_buku SET kondisi_fisik = 'HANCUR' WHERE kode_eksemplar = 'BK001-EX01']', -2290);
    uji('TC-06', 'FK: kategori induk tidak ada',
        q'[INSERT INTO buku (id_kategori, judul, penulis) VALUES (999999, 'Yatim', 'X')]', -2291);
    uji('TC-07', 'FK: hapus kategori yang masih punya buku',
        q'[DELETE FROM kategori WHERE nama_kategori = 'Basis Data']', -2292);
    uji('TC-08', 'CHECK: jatuh tempo sebelum tanggal pinjam',
        q'[INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
           VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK001-EX02'),
                   (SELECT id_anggota FROM anggota WHERE kode_anggota = 'AGT-004'),
                   (SELECT MIN(id_petugas) FROM petugas), SYSDATE, SYSDATE - 5)]', -2290);

    -- ---- Trigger (negatif) ----
    uji('TC-09', 'Trigger: item sedang DIPINJAM',
        q'[INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_jatuh_tempo)
           VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK001-EX01'),
                   (SELECT id_anggota FROM anggota WHERE kode_anggota = 'AGT-004'),
                   (SELECT MIN(id_petugas) FROM petugas), SYSDATE + 7)]', -20001);
    uji('TC-10', 'Trigger: item RUSAK_BERAT',
        q'[INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_jatuh_tempo)
           VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK003-EX02'),
                   (SELECT id_anggota FROM anggota WHERE kode_anggota = 'AGT-004'),
                   (SELECT MIN(id_petugas) FROM petugas), SYSDATE + 7)]', -20003);
    uji('TC-11', 'Trigger: anggota DIBLOKIR',
        q'[INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_jatuh_tempo)
           VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK001-EX02'),
                   (SELECT id_anggota FROM anggota WHERE kode_anggota = 'AGT-003'),
                   (SELECT MIN(id_petugas) FROM petugas), SYSDATE + 7)]', -20004);

    -- ---- Trigger (positif): pinjam -> status item, kembali -> status item ----
    uji('TC-12', 'Trigger: pinjam BK001-EX02 oleh AGT-004 (valid)',
        q'[INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_jatuh_tempo)
           VALUES ((SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK001-EX02'),
                   (SELECT id_anggota FROM anggota WHERE kode_anggota = 'AGT-004'),
                   (SELECT MIN(id_petugas) FROM petugas), SYSDATE + 7)]', 0);
    cek('TC-13', 'Status item otomatis DIPINJAM',
        q'[SELECT status_ketersediaan FROM item_buku WHERE kode_eksemplar = 'BK001-EX02']', 'DIPINJAM');
    uji('TC-14', 'Pengembalian BK001-EX02 (valid)',
        q'[UPDATE peminjaman SET tanggal_kembali = SYSDATE
            WHERE tanggal_kembali IS NULL
              AND id_item_buku = (SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK001-EX02')]', 0);
    cek('TC-15', 'Status item otomatis AVAILABLE',
        q'[SELECT status_ketersediaan FROM item_buku WHERE kode_eksemplar = 'BK001-EX02']', 'AVAILABLE');
    cek('TC-16', 'Status transaksi otomatis DIKEMBALIKAN',
        q'[SELECT MAX(p.status_transaksi) FROM peminjaman p
            WHERE p.tanggal_pinjam >= TRUNC(SYSDATE)
              AND p.id_item_buku = (SELECT id_item_buku FROM item_buku WHERE kode_eksemplar = 'BK001-EX02')]', 'DIKEMBALIKAN');

    -- ---- VIEW ----
    uji('TC-17', 'VIEW READ ONLY menolak UPDATE',
        q'[UPDATE v_item_tersedia SET kondisi_fisik = 'BAIK']', -42399);
    uji('TC-18', 'WITH CHECK OPTION menolak INSERT di luar filter',
        q'[INSERT INTO v_anggota_aktif (kode_anggota, nama_lengkap, email, status_anggota)
           VALUES ('AGT-X', 'Uji Tolak', 'x.sintetis@example.com', 'DIBLOKIR')]', -1402);
    uji('TC-19', 'Simple view menerima UPDATE valid',
        q'[UPDATE v_anggota_aktif SET nama_lengkap = 'Rina Uji' WHERE kode_anggota = 'AGT-001']', 0);

    -- ---- Procedure & exception handling ----
    uji('TC-20', 'sp_pinjam_buku: eksemplar tidak ada',
        q'[BEGIN sp_pinjam_buku('XXX', 'AGT-001', 'Sari Wulandari', 7); END;]', -20010);
    uji('TC-21', 'sp_pinjam_buku: lama pinjam 99 hari',
        q'[BEGIN sp_pinjam_buku('BK001-EX02', 'AGT-001', 'Sari Wulandari', 99); END;]', -20014);
    uji('TC-22', 'sp_pinjam_buku: pinjaman ke-3 AGT-001 (valid)',
        q'[BEGIN sp_pinjam_buku('BK001-EX02', 'AGT-001', 'Sari Wulandari', 7); END;]', 0);
    uji('TC-23', 'sp_kembalikan_buku: eksemplar tidak sedang dipinjam',
        q'[BEGIN sp_kembalikan_buku('BK004-EX01X'); END;]', -20015);

    -- ---- Pemulihan ----
    ROLLBACK;
    SELECT COUNT(*) INTO v_aktif_sesudah FROM peminjaman WHERE tanggal_kembali IS NULL;
    DBMS_OUTPUT.PUT_LINE('TC-24 | ROLLBACK memulihkan data uji | expected=' || v_aktif_sebelum
        || ' | actual=' || v_aktif_sesudah || ' | '
        || CASE WHEN v_aktif_sebelum = v_aktif_sesudah THEN 'PASS' ELSE 'FAIL' END);
END;
/

-- SMOKE TEST pasca-deployment (jumlah baris tiap tabel)
SELECT 'kategori' AS tabel, COUNT(*) AS jml FROM kategori UNION ALL
SELECT 'buku', COUNT(*) FROM buku UNION ALL
SELECT 'item_buku', COUNT(*) FROM item_buku UNION ALL
SELECT 'anggota', COUNT(*) FROM anggota UNION ALL
SELECT 'petugas', COUNT(*) FROM petugas UNION ALL
SELECT 'peminjaman', COUNT(*) FROM peminjaman;
