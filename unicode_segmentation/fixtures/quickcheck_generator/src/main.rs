// Captures the inputs of the original unicode-segmentation 1.12.0 properties.
// QuickCheck 0.7.2 performs its original default test loop and String generation.
// The five property bodies below are unchanged except for the capture call.
// Output uses Unicode scalar values so fixture conversion preserves every byte.
use quickcheck::quickcheck;
use unicode_segmentation::UnicodeSegmentation;

fn capture(name: &str, s: &str) {
    let scalars = s.chars().map(|ch| format!("{:x}", ch as u32)).collect::<Vec<_>>();
    println!("{}\t{}", name, scalars.join(" "));
}

fn quickcheck_forward_reverse_graphemes_extended(s: String) -> bool {
    capture("quickcheck_forward_reverse_graphemes_extended", &s);
    let a = s.graphemes(true).collect::<Vec<_>>();
    let mut b = s.graphemes(true).rev().collect::<Vec<_>>();
    b.reverse();
    a == b
}

fn quickcheck_forward_reverse_graphemes_legacy(s: String) -> bool {
    capture("quickcheck_forward_reverse_graphemes_legacy", &s);
    let a = s.graphemes(false).collect::<Vec<_>>();
    let mut b = s.graphemes(false).rev().collect::<Vec<_>>();
    b.reverse();
    a == b
}

fn quickcheck_join_graphemes(s: String) -> bool {
    capture("quickcheck_join_graphemes", &s);
    let a = s.graphemes(true).collect::<String>();
    let b = s.graphemes(false).collect::<String>();
    a == s && b == s
}

fn quickcheck_forward_reverse_words(s: String) -> bool {
    capture("quickcheck_forward_reverse_words", &s);
    let a = s.split_word_bounds().collect::<Vec<_>>();
    let mut b = s.split_word_bounds().rev().collect::<Vec<_>>();
    b.reverse();
    a == b
}

fn quickcheck_join_words(s: String) -> bool {
    capture("quickcheck_join_words", &s);
    let a = s.split_word_bounds().collect::<String>();
    a == s
}

fn main() {
    // These are QuickCheck 0.7.2's defaults. Pinning the environment prevents a
    // caller's unrelated QuickCheck settings from changing the captured run.
    std::env::set_var("QUICKCHECK_TESTS", "100");
    std::env::set_var("QUICKCHECK_MAX_TESTS", "10000");
    std::env::set_var("QUICKCHECK_GENERATOR_SIZE", "100");
    std::env::set_var("QUICKCHECK_MIN_TESTS_PASSED", "0");
    quickcheck(quickcheck_forward_reverse_graphemes_extended as fn(String) -> bool);
    quickcheck(quickcheck_forward_reverse_graphemes_legacy as fn(String) -> bool);
    quickcheck(quickcheck_join_graphemes as fn(String) -> bool);
    quickcheck(quickcheck_forward_reverse_words as fn(String) -> bool);
    quickcheck(quickcheck_join_words as fn(String) -> bool);
}
