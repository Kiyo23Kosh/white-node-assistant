-- =====================================================================
-- File 02: TRIGGER, PROCEDURE, CURSOR, EXCEPTION HANDLING (bagian D07)
-- Dijalankan SEBELUM seed data karena seed peminjaman memakai trigger.
-- =====================================================================
SET SERVEROUTPUT ON

-- 1. TRIGGER: validasi + sinkronisasi status item_buku
--    Kode error: -20001 item tidak tersedia | -20002 item tidak ada
--                -20003 kondisi RUSAK_BERAT  | -20004 anggota DIBLOKIR
--                -20005 pengembalian tidak boleh dibatalkan
CREATE OR REPLACE TRIGGER trg_peminjaman_status_item
BEFORE INSERT OR UPDATE ON peminjaman
FOR EACH ROW
DECLARE
    v_status     item_buku.status_ketersediaan%TYPE;
    v_kondisi    item_buku.kondisi_fisik%TYPE;
    v_st_anggota anggota.status_anggota%TYPE;
BEGIN
    IF INSERTING THEN
        BEGIN
            SELECT status_ketersediaan, kondisi_fisik
              INTO v_status, v_kondisi
              FROM item_buku
             WHERE id_item_buku = :NEW.id_item_buku
               FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20002, 'Item buku tidak ditemukan.');
        END;

        IF v_kondisi = 'RUSAK_BERAT' THEN
            RAISE_APPLICATION_ERROR(-20003, 'Item buku rusak berat dan tidak boleh dipinjam.');
        END IF;

        IF v_status <> 'AVAILABLE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Item buku tidak tersedia (status saat ini: ' || v_status || ').');
        END IF;

        SELECT status_anggota INTO v_st_anggota
          FROM anggota WHERE id_anggota = :NEW.id_anggota;
        IF v_st_anggota = 'DIBLOKIR' THEN
            RAISE_APPLICATION_ERROR(-20004, 'Anggota berstatus DIBLOKIR dan tidak boleh meminjam.');
        END IF;

        :NEW.status_transaksi := 'AKTIF';
        UPDATE item_buku SET status_ketersediaan = 'DIPINJAM'
         WHERE id_item_buku = :NEW.id_item_buku;

    ELSIF UPDATING THEN
        IF :OLD.tanggal_kembali IS NOT NULL AND :NEW.tanggal_kembali IS NULL THEN
            RAISE_APPLICATION_ERROR(-20005, 'Pengembalian yang sudah tercatat tidak boleh dibatalkan.');
        END IF;

        IF :NEW.tanggal_kembali IS NOT NULL AND :OLD.tanggal_kembali IS NULL THEN
            :NEW.status_transaksi := 'DIKEMBALIKAN';
            UPDATE item_buku SET status_ketersediaan = 'AVAILABLE'
             WHERE id_item_buku = :NEW.id_item_buku;
        END IF;
    END IF;
END;
/

-- 2. PROCEDURE peminjaman (aturan maks. 3 pinjaman aktif ada di sini, bukan di trigger,
--    karena query ke tabel peminjaman dari row-trigger peminjaman memicu ORA-04091).
--    Kode error: -20010 eksemplar | -20011 anggota | -20012 petugas
--                -20013 batas 3 pinjaman | -20014 lama pinjam tidak valid
CREATE OR REPLACE PROCEDURE sp_pinjam_buku (
    p_kode_eksemplar IN item_buku.kode_eksemplar%TYPE,
    p_kode_anggota   IN anggota.kode_anggota%TYPE,
    p_nama_petugas   IN petugas.nama_petugas%TYPE,
    p_lama_hari      IN NUMBER DEFAULT 7
) IS
    c_maks_pinjam CONSTANT PLS_INTEGER := 3;
    v_id_item     item_buku.id_item_buku%TYPE;
    v_id_anggota  anggota.id_anggota%TYPE;
    v_id_petugas  petugas.id_petugas%TYPE;
    v_aktif       PLS_INTEGER;
BEGIN
    BEGIN
        SELECT id_item_buku INTO v_id_item FROM item_buku
         WHERE kode_eksemplar = p_kode_eksemplar;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20010, 'Kode eksemplar tidak ditemukan: ' || p_kode_eksemplar);
    END;

    BEGIN
        SELECT id_anggota INTO v_id_anggota FROM anggota
         WHERE kode_anggota = p_kode_anggota;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20011, 'Kode anggota tidak ditemukan: ' || p_kode_anggota);
    END;

    BEGIN
        SELECT id_petugas INTO v_id_petugas FROM petugas
         WHERE nama_petugas = p_nama_petugas
         FETCH FIRST 1 ROW ONLY;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20012, 'Petugas tidak ditemukan: ' || p_nama_petugas);
    END;

    IF p_lama_hari IS NULL OR p_lama_hari < 1 OR p_lama_hari > 30 THEN
        RAISE_APPLICATION_ERROR(-20014, 'Lama pinjam harus 1-30 hari.');
    END IF;

    SELECT COUNT(*) INTO v_aktif FROM peminjaman
     WHERE id_anggota = v_id_anggota AND tanggal_kembali IS NULL;
    IF v_aktif >= c_maks_pinjam THEN
        RAISE_APPLICATION_ERROR(-20013, 'Batas ' || c_maks_pinjam || ' pinjaman aktif tercapai.');
    END IF;

    INSERT INTO peminjaman (id_item_buku, id_anggota, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo)
    VALUES (v_id_item, v_id_anggota, v_id_petugas, SYSDATE, SYSDATE + p_lama_hari);
END sp_pinjam_buku;
/

-- 3. PROCEDURE pengembalian (-20015: tidak ada peminjaman aktif untuk eksemplar tsb)
CREATE OR REPLACE PROCEDURE sp_kembalikan_buku (
    p_kode_eksemplar IN item_buku.kode_eksemplar%TYPE
) IS
BEGIN
    UPDATE peminjaman
       SET tanggal_kembali = SYSDATE
     WHERE tanggal_kembali IS NULL
       AND id_item_buku = (SELECT id_item_buku FROM item_buku
                            WHERE kode_eksemplar = p_kode_eksemplar);
    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20015, 'Tidak ada peminjaman aktif untuk eksemplar ' || p_kode_eksemplar);
    END IF;
END sp_kembalikan_buku;
/

-- 4. PROCEDURE dengan EXPLICIT CURSOR: tandai pinjaman melewati jatuh tempo
CREATE OR REPLACE PROCEDURE sp_update_terlambat IS
    CURSOR c_telat IS
        SELECT p.id_peminjaman, a.nama_lengkap, ib.kode_eksemplar,
               TRUNC(SYSDATE) - TRUNC(p.tanggal_jatuh_tempo) AS hari_telat
          FROM peminjaman p
          JOIN anggota   a  ON a.id_anggota = p.id_anggota
          JOIN item_buku ib ON ib.id_item_buku = p.id_item_buku
         WHERE p.tanggal_kembali IS NULL
           AND p.status_transaksi = 'AKTIF'
           AND p.tanggal_jatuh_tempo < SYSDATE
           FOR UPDATE OF p.status_transaksi;
    v_jumlah PLS_INTEGER := 0;
BEGIN
    FOR r IN c_telat LOOP
        UPDATE peminjaman SET status_transaksi = 'TERLAMBAT' WHERE CURRENT OF c_telat;
        v_jumlah := v_jumlah + 1;
        DBMS_OUTPUT.PUT_LINE('TERLAMBAT: ' || r.kode_eksemplar || ' - ' || r.nama_lengkap
                             || ' (' || r.hari_telat || ' hari)');
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Total ditandai terlambat: ' || v_jumlah);
END sp_update_terlambat;
/
