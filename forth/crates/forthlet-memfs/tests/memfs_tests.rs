use forthlet_memfs::memfs::MemFs;
use forthlet_vfs::dirs::FsDirs;
use forthlet_vfs::io::FsFiles;
use forthlet_vfs::meta::FsMeta;
use forthlet_vfs::types::{Access, SEEK_END, SEEK_SET, errno::*};

#[test]
fn memfs_round_trip() {
    let mut fs = MemFs::new();
    let fd = fs.open("/t.txt", Access::Create).unwrap();
    assert_eq!(fs.write(fd, b"hello").unwrap(), 5);
    assert_eq!(fs.read(fd, &mut [0; 4]), Err(EBADF)); // creat is write-only
    fs.close(fd).unwrap();
    let fd = fs.open("t.txt", Access::ReadWrite).unwrap();
    assert_eq!(fs.seek(fd, 0, SEEK_END), Ok(5));
    fs.write(fd, b" world").unwrap();
    assert_eq!(fs.seek(fd, 6, SEEK_SET), Ok(6));
    let mut buf = [0; 16];
    assert_eq!(fs.read(fd, &mut buf), Ok(5));
    assert_eq!(&buf[..5], b"world");
    assert_eq!(fs.fstat(fd).unwrap().size, 11);
    fs.close(fd).unwrap();
    assert_eq!(fs.close(fd), Err(EBADF));
    assert_eq!(
        fs.take_changes(),
        vec![("/t.txt".into(), Some(b"hello world".to_vec()))]
    );
    assert!(!fs.has_changes());
}

#[test]
fn memfs_dirs_and_names() {
    let mut fs = MemFs::new();
    assert_eq!(fs.open("/d/x", Access::Create), Err(ENOENT));
    fs.mkdir("/d").unwrap();
    assert_eq!(fs.mkdir("/d"), Err(EEXIST));
    fs.chdir("/d").unwrap();
    let fd = fs.open("x", Access::Create).unwrap();
    fs.close(fd).unwrap();
    assert_eq!(fs.list_dir(".").unwrap(), vec!["x".to_string()]);
    assert_eq!(fs.rmdir("/d"), Err(ENOTEMPTY));
    fs.rename("x", "/y").unwrap();
    assert_eq!(fs.stat("/y").unwrap().size, 0);
    assert_eq!(fs.stat("/d/x"), Err(ENOENT));
    fs.rmdir("/d").unwrap();
    fs.remove("/y").unwrap();
    assert_eq!(fs.remove("/y"), Err(ENOENT));
    let changes = fs.take_changes();
    assert!(changes.iter().all(|(_, d)| d.is_none()));
}

#[test]
fn memfs_sees_the_embedded_library() {
    assert!(
        forthlet_embedded::embedded::lib_file("/forthlet/lib/core/minimal.fth").is_some(),
        "lib/core/minimal.fth is not embedded"
    );
    let mut fs = MemFs::new();
    assert!(fs.stat("/forthlet/lib").unwrap().dir);
    assert!(
        fs.list_dir("/forthlet/lib/core")
            .unwrap()
            .contains(&"minimal.fth".to_string())
    );
    assert!(fs.list_dir("/").unwrap().contains(&"forthlet".to_string()));
    let src = fs.read_whole("/forthlet/lib/core/minimal.fth").unwrap();
    assert!(!src.is_empty());
    assert_eq!(fs.remove("/forthlet/lib/core/minimal.fth"), Err(EACCES));
    // writing copies it; the copy shadows the embedded one
    let fd = fs
        .open("/forthlet/lib/core/minimal.fth", Access::ReadWrite)
        .unwrap();
    fs.write(fd, b"|").unwrap();
    fs.close(fd).unwrap();
    assert_eq!(fs.get("/forthlet/lib/core/minimal.fth").unwrap()[0], b'|');
}
