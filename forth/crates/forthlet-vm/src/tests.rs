use super::*;

/// Boot a VM, interpret `src` to the end, return (output, stack).
fn forth(src: &str) -> (String, Vec<i32>) {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.feed(src.as_bytes());
    vm.close_input();
    assert_eq!(vm.run(1_000_000), Status::Halted, "for {src:?}");
    (
        String::from_utf8_lossy(&vm.take_output()).into(),
        vm.stack(),
    )
}

fn stack(src: &str) -> Vec<i32> {
    forth(src).1
}

fn out(src: &str) -> String {
    forth(src).0
}

// ---- machine --------------------------------------------------------

#[test]
fn new_vm_has_stacks_inside_memory() {
    let vm = Vm::new(DEFAULT_MEMORY);
    assert_eq!(vm.r0 as usize, DEFAULT_MEMORY);
    assert_eq!(vm.s0, vm.r0 - STACK_BYTES);
    assert_eq!(vm.depth(), 0);
}

#[test]
fn every_primitive_has_its_index_as_token() {
    for (i, (p, _, _)) in PRIMS.iter().enumerate() {
        assert_eq!(p.token(), i as u32);
        assert_eq!(Prim::from_token(i as u32), Some(*p));
    }
    assert_eq!(Prim::from_token(PRIMS.len() as u32), None);
}

#[test]
fn boot_defines_every_primitive() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    for (p, name, _) in PRIMS {
        let (xt, _) = vm.find(name.as_bytes()).unwrap().expect(name);
        assert_eq!(vm.fetch(xt).unwrap(), p.token(), "{name}");
    }
}

#[test]
fn hand_assembled_colon_word_runs() {
    // SQUARE: DOCOL DUP * EXIT, then 7 SQUARE via call().
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    let sq = vm.colon("SQUARE").unwrap();
    vm.comma(vm.prim_xt(Prim::Dup)).unwrap();
    vm.comma(vm.prim_xt(Prim::Star)).unwrap();
    vm.comma(vm.prim_xt(Prim::Exit)).unwrap();
    vm.upsh(7).unwrap();
    vm.call(sq).unwrap();
    assert_eq!(vm.run(100), Status::Halted);
    assert_eq!(vm.stack(), vec![49]);
}

#[test]
fn step_limit_stops_an_endless_loop() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    let spin = vm.colon("FOREVER").unwrap();
    let top = vm.here();
    vm.branch_to(Prim::Branch, top).unwrap();
    vm.call(spin).unwrap();
    assert_eq!(vm.run(1000), Status::StepLimit);
}

#[test]
fn input_can_arrive_in_pieces() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    vm.feed(b"2 3");
    assert_eq!(vm.run(10_000), Status::NeedInput);
    vm.feed(b"0 +\n");
    assert_eq!(vm.run(10_000), Status::NeedInput);
    assert_eq!(vm.stack(), vec![32]);
}

// ---- stack and arithmetic ----------------------------------------------

#[test]
fn stack_primitives() {
    assert_eq!(stack("1 2 DROP"), vec![1]);
    assert_eq!(stack("1 DUP"), vec![1, 1]);
    assert_eq!(stack("1 2 SWAP"), vec![2, 1]);
    assert_eq!(stack("1 2 OVER"), vec![1, 2, 1]);
}

#[test]
fn arithmetic_and_logic() {
    assert_eq!(stack("2 3 +"), vec![5]);
    assert_eq!(stack("2 3 -"), vec![-1]);
    assert_eq!(stack("6 7 *"), vec![42]);
    assert_eq!(stack("17 5 /MOD"), vec![2, 3]);
    assert_eq!(stack("-17 5 /MOD"), vec![-2, -3]);
    assert_eq!(stack("12 10 AND 12 10 OR 12 10 XOR"), vec![8, 14, 6]);
    assert_eq!(stack("-1 -1 NAND 0 0 NAND"), vec![0, -1]);
    assert_eq!(stack("1 3 LSHIFT -8 28 RSHIFT 1 32 LSHIFT"), vec![8, 15, 0]);
    assert_eq!(stack("1 2 < 2 1 < -1 0 <"), vec![-1, 0, -1]);
}

#[test]
fn return_stack() {
    assert_eq!(stack(": T 5 >R R@ R> ; T"), vec![5, 5]);
}

#[test]
fn memory_access() {
    assert_eq!(stack("305419896 256 ! 256 @"), vec![305419896]);
    assert_eq!(stack("65 300 C! 300 C@"), vec![65]);
    assert_eq!(stack("4660 256 ! 256 C@"), vec![0x34]);
}

#[test]
fn stack_pointers() {
    // DUP as the sw-cor24-forth layers define it: SP@ @
    assert_eq!(stack("9 SP@ @"), vec![9, 9]);
    // DROP: SP@ CELL + SP!
    assert_eq!(stack("1 2 SP@ 4 + SP!"), vec![1]);
    assert_eq!(stack(": T 7 >R RP@ @ R> DROP ; T"), vec![7]);
}

// ---- dictionary and compiler --------------------------------------------

#[test]
fn system_variables() {
    assert_eq!(stack("BASE @"), vec![10]);
    assert_eq!(stack("STATE @"), vec![0]);
    let (_, s) = forth("HERE @ 7 , HERE @ SWAP -");
    assert_eq!(s, vec![4]);
    let (_, s) = forth("HERE @ 1 C, 2 C, HERE @ SWAP -");
    assert_eq!(s, vec![2]);
    let (_, s) = forth("HERE @ 10 ALLOT HERE @ SWAP -");
    assert_eq!(s, vec![10]);
}

#[test]
fn colon_definitions() {
    assert_eq!(stack(": SQ DUP * ; 7 SQ"), vec![49]);
    assert_eq!(stack(": A 1 ; : B A A + ; B"), vec![2]);
}

#[test]
fn definition_is_hidden_until_semicolon() {
    // A redefinition can call the old word of the same name.
    assert_eq!(stack(": X 1 ; : X X 10 + ; X"), vec![11]);
}

#[test]
fn find_and_execute() {
    // Inside a definition, so the interpreter's own WORD does not reuse
    // the buffer before FIND reads it.
    let (_, s) = forth(": T WORD FIND ; T DUP");
    assert_eq!(s.len(), 2);
    assert_eq!(s[1], -1);
    assert_eq!(stack(": T WORD FIND DROP EXECUTE ; 3 T DUP"), vec![3, 3]);
    let (_, s) = forth(": T WORD FIND ; T NOSUCH");
    assert_eq!(s[1], 0);
    let (_, s) = forth(": T WORD FIND ; T [");
    assert_eq!(s[1], 1);
}

#[test]
fn immediate_words() {
    // ['] and IMMEDIATE build IF/THEN the way minimal.fth does.
    let src = ": IF ['] 0BRANCH , HERE @ 0 , ; IMMEDIATE
               : THEN HERE @ OVER - SWAP ! ; IMMEDIATE
               : T IF 11 THEN 22 ;
               -1 T 0 T";
    assert_eq!(stack(src), vec![11, 22, 22]);
}

#[test]
fn brackets_switch_state() {
    assert_eq!(stack(": T [ 2 3 + ] LIT [ , ] ; T"), vec![5]);
}

#[test]
fn create_and_docol() {
    // CONSTANT as lowlevel.fth defines it (with 4-byte cells).
    let src = ": CONSTANT CREATE ,DOCOL ['] LIT , , ['] EXIT , ;
               42 CONSTANT ANSWER ANSWER";
    assert_eq!(stack(src), vec![42]);
}

#[test]
fn number_parsing() {
    assert_eq!(stack("-12 $ff"), vec![-12, 255]);
    assert_eq!(stack("16 BASE ! ff 10 BASE !"), vec![255]);
    let (_, s) = forth(": N WORD NUMBER ; N 99 N zz");
    assert_eq!(s, vec![99, 0, 0, -1]);
}

#[test]
fn counted_loops() {
    let src = ": DO ['] (DO) , HERE @ ; IMMEDIATE
               : LOOP ['] (LOOP) , HERE @ - , ; IMMEDIATE
               : T 0 5 0 DO I + LOOP ; T";
    assert_eq!(stack(src), vec![10]);
}

#[test]
fn qdo_skips_an_empty_loop() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    // T: DOCOL 3 3 (?DO) >skip 99 skip: EXIT
    let t = vm.colon("T").unwrap();
    for v in [3, 3] {
        vm.comma(vm.prim_xt(Prim::Lit)).unwrap();
        vm.comma(v).unwrap();
    }
    vm.comma(vm.prim_xt(Prim::QDo)).unwrap();
    let off = vm.here();
    vm.comma(0).unwrap();
    vm.comma(vm.prim_xt(Prim::Lit)).unwrap();
    vm.comma(99).unwrap();
    let skip = vm.here();
    vm.store(off, skip - off).unwrap();
    vm.comma(vm.prim_xt(Prim::Exit)).unwrap();
    vm.call(t).unwrap();
    assert_eq!(vm.run(100), Status::Halted);
    assert_eq!(vm.stack(), Vec::<i32>::new());
}

// ---- input and output ---------------------------------------------------

#[test]
fn emit_type_dot() {
    assert_eq!(out("72 EMIT 105 EMIT"), "Hi");
    assert_eq!(out("42 . -7 ."), "42 -7 ");
    assert_eq!(out("255 16 BASE ! ."), "FF ");
    assert_eq!(out("72 300 C! 105 301 C! 300 2 TYPE"), "Hi");
}

#[test]
fn key_reads_input() {
    assert_eq!(stack("KEY A"), vec![b'A' as i32]);
}

#[test]
fn eol_store_ends_the_line() {
    assert_eq!(stack("1 EOL!\n2"), vec![1, 2]);
}

#[test]
fn bye_halts() {
    assert_eq!(stack("1 BYE 2"), vec![1]);
}

#[test]
fn ok_prompt_only_when_asked() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    vm.prompt = true;
    vm.feed(b"1 2 +\n");
    vm.close_input();
    vm.run(10_000);
    assert_eq!(String::from_utf8_lossy(&vm.take_output()), " ok\n");
}

// ---- errors ---------------------------------------------------------------

#[test]
fn unknown_word_reports_and_recovers() {
    let (o, s) = forth("1 2 NOSUCH 3\n4");
    assert_eq!(o, "NOSUCH ?\n");
    assert_eq!(s, vec![4]);
}

#[test]
fn underflow_reports_and_recovers() {
    let (o, s) = forth("DROP\n5");
    assert_eq!(o, "stack underflow\n");
    assert_eq!(s, vec![5]);
}

#[test]
fn divide_by_zero_reports() {
    assert_eq!(out("1 0 /MOD"), "division by zero\n");
}

#[test]
fn bad_address_reports() {
    assert!(out("-4 @").starts_with("bad address"));
}

#[test]
fn fault_without_kernel_is_returned() {
    let mut vm = Vm::new(1 << 16);
    vm.store(DICT_START, Prim::Drop.token()).unwrap();
    assert_eq!(vm.call(DICT_START), Err(Fault::StackUnderflow));
}

#[test]
fn include_reads_before_the_rest_of_the_line() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().unwrap();
    vm.include = |name| (name == "two.fth").then(|| b"2".to_vec());
    vm.feed(b"1 INCLUDE two.fth 3");
    vm.close_input();
    assert_eq!(vm.run(10_000), Status::Halted);
    assert_eq!(vm.stack(), vec![1, 2, 3]);
}

#[test]
fn include_of_a_missing_file_reports() {
    let (o, _) = forth("INCLUDE nowhere.fth");
    assert_eq!(o, "INCLUDE: cannot open nowhere.fth\n");
}

// ---- files and images -----------------------------------------------

#[test]
fn written_files_go_to_the_host() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    let (id, ior) = vm.create_file("a.txt".into());
    assert_eq!(ior, 0);
    vm.cstore(0x2000, b'h').unwrap();
    vm.cstore(0x2001, b'i').unwrap();
    assert_eq!(vm.write_file(0x2000, 2, id).unwrap(), 0);
    assert_eq!(vm.close_file(id), 0);
    assert_eq!(vm.close_file(id), IOR_FAIL, "closed twice");
    assert_eq!(
        vm.take_written_files(),
        vec![("a.txt".to_string(), b"hi".to_vec())]
    );
}

#[test]
fn open_file_reads_through_the_include_resolver() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.include = |n| (n == "f").then(|| b"abc".to_vec());
    assert_eq!(vm.open_file("nope".into(), FAM_RO), (0, IOR_FAIL));
    let (id, ior) = vm.open_file("f".into(), FAM_RO);
    assert_eq!(ior, 0);
    assert_eq!(vm.read_file(0x2000, 2, id).unwrap(), (2, 0));
    assert_eq!(vm.read_file(0x2000, 9, id).unwrap(), (1, 0));
    assert_eq!(vm.read_file(0x2000, 9, id).unwrap(), (0, 0));
    assert_eq!(vm.write_file(0x2000, 1, id).unwrap(), IOR_FAIL, "read-only");
    assert_eq!(vm.close_file(id), 0);
    assert!(vm.take_written_files().is_empty());
}

#[test]
fn saved_image_boots_with_its_words() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.feed(b": SQ DUP * ;\n");
    vm.close_input();
    assert_eq!(vm.run(1_000_000), Status::Halted);
    let image = vm.save_image().unwrap();
    assert_eq!(&image[..8], IMAGE_MAGIC);

    let mut vm2 = Vm::new(1 << 18);
    vm2.load_image(&image).expect("load");
    vm2.feed(b"7 SQ .\n");
    vm2.close_input();
    assert_eq!(vm2.run(1_000_000), Status::Halted);
    assert_eq!(vm2.take_output(), b"49 ");
}

#[test]
fn bad_images_are_refused() {
    let mut vm = Vm::new(1 << 18);
    assert_eq!(vm.load_image(b"nope"), Err(ImageError::NotAnImage));
    let mut src = Vm::new(1 << 18);
    src.boot().expect("boot");
    let image = src.save_image().unwrap();
    assert_eq!(
        vm.load_image(&image[..image.len() - 1]),
        Err(ImageError::Truncated)
    );
    let mut moved = image.clone();
    moved[9] = 0x08; // origin 0x400 -> 0x800 (little-endian)
    assert!(matches!(
        vm.load_image(&moved),
        Err(ImageError::WrongOrigin(_))
    ));
}

#[test]
fn prim_token_names_a_primitive() {
    // WORD leaves a counted string; (PRIM) takes ( c-addr u ).
    let tok = |name: &str| stack(&format!(": T WORD DUP 1 + SWAP C@ (PRIM) ; T {name}"));
    let dup = PRIMS.iter().position(|(_, n, _)| *n == "DUP").unwrap() as i32;
    assert_eq!(tok("DUP"), vec![dup]);
    assert_eq!(tok("NOSUCH"), vec![-1]);
}

#[test]
fn undefined_raises_the_name_fault() {
    assert_eq!(out(": T WORD (UNDEFINED) ; T FROB 7 ."), "FROB ?\n");
    assert_eq!(out(": T 1 2 WORD DUP 1 + SWAP C@ (ABORT) ; 5 T boom 6 .\n7 ."), "boom\n7 ");
}

#[test]
fn written_files_can_be_read_back() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    let (id, _) = vm.create_file("w".into());
    vm.cstore(0x2000, b'z').unwrap();
    vm.write_file(0x2000, 1, id).unwrap();
    vm.close_file(id);
    let (id, ior) = vm.open_file("w".into(), FAM_RO);
    assert_eq!(
        ior, 0,
        "the include resolver does not have it; the session does"
    );
    assert_eq!(vm.read_file(0x3000, 9, id).unwrap(), (1, 0));
    assert_eq!(vm.cfetch(0x3000).unwrap(), b'z');
}

#[test]
fn prompt_follows_typed_lines_not_included_ones() {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.include = |n| (n == "f").then(|| b"1 .\n2 .\n3 .\n".to_vec());
    vm.prompt = true;
    vm.feed(b"INCLUDE f\n4 .\n");
    vm.close_input();
    assert_eq!(vm.run(1_000_000), Status::Halted);
    assert_eq!(
        String::from_utf8(vm.take_output()).unwrap(),
        "1 2 3  ok\n4  ok\n"
    );
}

/// Boot, set a host, interpret `src`; (output, stack).
fn with_host(src: &str, host: Option<HostFn>) -> (String, Vec<i32>) {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.host = host;
    vm.feed(src.as_bytes());
    vm.close_input();
    assert_eq!(vm.run(1_000_000), Status::Halted, "for {src:?}");
    (String::from_utf8_lossy(&vm.take_output()).into(), vm.stack())
}

#[test]
fn host_answers_a_request_into_the_buffer() {
    let host = HostFn(std::sync::Arc::new(|req: &str| match req {
        "ping" => (HOST_OK, b"pong".to_vec()),
        _ => (HOST_FAILED, format!("no {req}").into_bytes()),
    }));
    // ( req u buf max -- n ior ), then TYPE the reply.
    // The request is read and sent inside one word: WORD's buffer is reused.
    let src = ": B HERE @ 200 + ;
               : Q WORD DUP 1 + SWAP C@ B 64 HOST ;
               : Q2 WORD DUP 1 + SWAP C@ B 2 HOST ;
               Q ping . B SWAP TYPE
               Q frob . B SWAP TYPE
               Q2 ping . B SWAP TYPE";
    let (out, stack) = with_host(src, Some(host));
    assert_eq!(out, "0 pong1 no frob4 po");
    assert!(stack.is_empty());
    // No host: every request is unsupported.
    let (out, _) = with_host(": B HERE @ 200 + ; : Q WORD DUP 1 + SWAP C@ B 64 HOST ; Q ping . B SWAP TYPE", None);
    assert_eq!(out, "3 no host calls here: ping");
}

/// Boot with `defer_host`, interpret `src`, and drive it: every
/// `Status::HostCall` is answered by `answer` until the run halts.
fn with_deferred_host(src: &str, answer: &mut dyn FnMut(String) -> (u32, Vec<u8>)) -> (String, Vec<i32>, u32) {
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.defer_host = true;
    vm.feed(src.as_bytes());
    vm.close_input();
    let mut answers = 0;
    let status = loop {
        match vm.run(1_000_000) {
            Status::HostCall => {
                let req = vm.take_host_request().expect("a parked request");
                let (ior, reply) = answer(req);
                assert!(vm.answer_host(ior, reply));
                answers += 1;
            }
            status => break status,
        }
    };
    assert_eq!(status, Status::Halted, "for {src:?}");
    (String::from_utf8_lossy(&vm.take_output()).into(), vm.stack(), answers)
}

#[test]
fn deferred_host_parks_and_resumes() {
    // One request parks the VM; the answer completes the primitive and
    // the run continues as if HOST had answered immediately.
    let (out, stack, answers) = with_deferred_host(
        ": B HERE @ 200 + ;
           : Q WORD DUP 1 + SWAP C@ B 64 HOST ;
           Q ping . B SWAP TYPE",
        &mut |req| {
            assert_eq!(req, "ping");
            (HOST_OK, b"pong".to_vec())
        },
    );
    assert_eq!(out, "0 pong");
    assert!(stack.is_empty());
    assert_eq!(answers, 1);

    // A denial is an ior like any other: Forth sees HOST_DENIED.
    let (out, _, _) = with_deferred_host(
        ": B HERE @ 200 + ; : Q WORD DUP 1 + SWAP C@ B 64 HOST ; Q ping . B SWAP TYPE",
        &mut |_| (HOST_DENIED, "not allowed".into()),
    );
    assert_eq!(out, "2 not allowed");
}

#[test]
fn deferred_host_truncates_like_an_immediate_host() {
    // The reply is cut to `max`, and an OK turns into HOST_TRUNCATED.
    let (out, _, _) = with_deferred_host(
        ": B HERE @ 200 + ; : Q WORD DUP 1 + SWAP C@ B 2 HOST ; Q ping . B SWAP TYPE",
        &mut |_| (HOST_OK, b"pong".to_vec()),
    );
    assert_eq!(out, "4 po");
}

#[test]
fn deferred_host_take_twice_gives_the_same_request() {
    // The request stays parked until it is answered, so a driver can
    // look twice (or ask the user before deciding).
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.defer_host = true;
    vm.feed(b": B HERE @ 200 + ; : Q WORD DUP 1 + SWAP C@ B 64 HOST ; Q ping\n");
    assert_eq!(vm.run(1_000_000), Status::HostCall);
    assert_eq!(vm.take_host_request().as_deref(), Some("ping"));
    assert_eq!(vm.take_host_request().as_deref(), Some("ping"));
    // An interrupt (Stop button) drops the parked request; a stray
    // answer is refused.
    assert!(vm.interrupt());
    assert_eq!(vm.take_host_request(), None);
    assert!(!vm.answer_host(HOST_OK, b"late".to_vec()));
    assert_eq!(vm.run(1_000_000), Status::NeedInput);
    assert!(String::from_utf8_lossy(&vm.take_output()).contains("interrupted"));
}

#[test]
fn without_defer_the_host_hook_answers_immediately() {
    // defer_host is off by default: the CLI path is unchanged.
    let mut vm = Vm::new(1 << 18);
    vm.boot().expect("boot");
    vm.host = Some(HostFn(std::sync::Arc::new(|_| (HOST_OK, b"now".to_vec()))));
    vm.feed(b": B HERE @ 200 + ; : Q WORD DUP 1 + SWAP C@ B 64 HOST ; Q ping . B SWAP TYPE\n");
    vm.close_input();
    assert_eq!(vm.run(1_000_000), Status::Halted);
    assert_eq!(String::from_utf8_lossy(&vm.take_output()), "0 now");
}
