-- =====================================================================
-- INF209 Basis Data | White Node Assistant | Peminjaman Buku Perpustakaan UPJ
-- File 01: DDL (D03) - dapat dijalankan ulang dari skema kosong
-- =====================================================================
SET SERVEROUTPUT ON

-- 0. RESET (agar skrip bisa dijalankan berulang kali)
BEGIN
    FOR v IN (SELECT view_name FROM user_views
              WHERE view_name IN ('V_ITEM_TERSEDIA','V_ANGGOTA_AKTIF',
                                  'V_RINGKASAN_BUKU','V_PEMINJAMAN_DETAIL','V_SEMENTARA')) LOOP
        EXECUTE IMMEDIATE 'DROP VIEW ' || v.view_name;
    END LOOP;
    FOR p IN (SELECT object_name FROM user_objects
              WHERE object_type = 'PROCEDURE'
                AND object_name IN ('SP_PINJAM_BUKU','SP_KEMBALIKAN_BUKU','SP_UPDATE_TERLAMBAT')) LOOP
        EXECUTE IMMEDIATE 'DROP PROCEDURE ' || p.object_name;
    END LOOP;
    FOR t IN (SELECT table_name FROM user_tables
              WHERE table_name IN ('PEMINJAMAN','ITEM_BUKU','BUKU','KATEGORI','ANGGOTA','PETUGAS')) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- 1. DDL: 6 TABEL UTAMA (peminjaman per item_buku / eksemplar)
CREATE TABLE kategori (
    id_kategori     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nama_kategori   VARCHAR2(100) NOT NULL UNIQUE
);

CREATE TABLE buku (
    id_buku         NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_kategori     NUMBER NOT NULL,
    judul           VARCHAR2(200) NOT NULL,
    penulis         VARCHAR2(150) NOT NULL,
    penerbit        VARCHAR2(150),
    tahun_terbit    NUMBER(4),
    isbn            VARCHAR2(30) UNIQUE,
    CONSTRAINT fk_buku_kategori FOREIGN KEY (id_kategori) REFERENCES kategori (id_kategori),
    -- batas atas dilonggarkan: CHECK tidak boleh memakai SYSDATE
    CONSTRAINT chk_buku_tahun CHECK (tahun_terbit BETWEEN 1900 AND 2100)
);

CREATE TABLE item_buku (
    id_item_buku        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_buku             NUMBER NOT NULL,
    kode_eksemplar      VARCHAR2(50) NOT NULL UNIQUE,
    kondisi_fisik       VARCHAR2(20) DEFAULT 'BAIK' NOT NULL,
    status_ketersediaan VARCHAR2(20) DEFAULT 'AVAILABLE' NOT NULL,
    CONSTRAINT fk_item_buku FOREIGN KEY (id_buku) REFERENCES buku (id_buku),
    CONSTRAINT chk_kondisi_fisik CHECK (kondisi_fisik IN ('BAIK','RUSAK_RINGAN','RUSAK_BERAT')),
    CONSTRAINT chk_status_tersedia CHECK (status_ketersediaan IN ('AVAILABLE','DIPINJAM','NONAKTIF'))
);

CREATE TABLE anggota (
    id_anggota      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    kode_anggota    VARCHAR2(30) NOT NULL UNIQUE,
    nama_lengkap    VARCHAR2(150) NOT NULL,
    email           VARCHAR2(150) NOT NULL UNIQUE,
    status_anggota  VARCHAR2(20) DEFAULT 'AKTIF' NOT NULL,
    CONSTRAINT chk_status_anggota CHECK (status_anggota IN ('AKTIF','DIBLOKIR'))
);

CREATE TABLE petugas (
    id_petugas      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nama_petugas    VARCHAR2(150) NOT NULL,
    jabatan         VARCHAR2(50) DEFAULT 'PUSTAKAWAN' NOT NULL
);

CREATE TABLE peminjaman (
    id_peminjaman       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_item_buku        NUMBER NOT NULL,
    id_anggota          NUMBER NOT NULL,
    id_petugas          NUMBER NOT NULL,
    tanggal_pinjam      DATE DEFAULT SYSDATE NOT NULL,
    tanggal_jatuh_tempo DATE NOT NULL,
    tanggal_kembali     DATE,
    status_transaksi    VARCHAR2(20) DEFAULT 'AKTIF' NOT NULL,
    CONSTRAINT fk_pinjam_item    FOREIGN KEY (id_item_buku) REFERENCES item_buku (id_item_buku),
    CONSTRAINT fk_pinjam_anggota FOREIGN KEY (id_anggota)   REFERENCES anggota (id_anggota),
    CONSTRAINT fk_pinjam_petugas FOREIGN KEY (id_petugas)   REFERENCES petugas (id_petugas),
    CONSTRAINT chk_tgl_tempo  CHECK (tanggal_jatuh_tempo >= tanggal_pinjam),
    CONSTRAINT chk_tgl_kembali CHECK (tanggal_kembali IS NULL OR tanggal_kembali >= tanggal_pinjam),
    CONSTRAINT chk_status_trx CHECK (status_transaksi IN ('AKTIF','DIKEMBALIKAN','TERLAMBAT'))
);

-- 2. INDEX bantu (pencarian item available per buku)
CREATE INDEX idx_item_buku_status ON item_buku (id_buku, status_ketersediaan);
