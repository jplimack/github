//! Fails every stage on purpose: unformatted, a clippy warning, and a wrong answer.
pub fn add(a:u32,b:u32)->u32{
    return a-b;
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn adds() { assert_eq!(add(2,3),5); }
}
