//! What FairSpillPool admits, shown without queries or error dumps.
//! Units are bytes; the pool holds 100.
use std::sync::Arc;

use datafusion_execution::memory_pool::{FairSpillPool, MemoryConsumer, MemoryPool};

fn pool() -> Arc<dyn MemoryPool> {
    Arc::new(FairSpillPool::new(100))
}

/// A share granted earlier is not taken back when the share shrinks, and the
/// spillable check looks at one reservation, so the total can pass the limit.
#[test]
fn total_can_exceed_the_limit() {
    let pool = pool();
    let a = MemoryConsumer::new("a").with_can_spill(true).register(&pool);
    a.try_grow(80).unwrap(); // one spillable registration: share 100
    let b = MemoryConsumer::new("b").with_can_spill(true).register(&pool);
    // two registrations: share 50. `a` keeps its 80.
    b.try_grow(30).unwrap();
    println!("limit 100, reserved {}", pool.reserved());
    assert_eq!(pool.reserved(), 110);
    // `a` is above its share and cannot grow by one byte.
    let err = a.try_grow(1).unwrap_err().to_string();
    println!("{err}");
    assert!(err.contains("50.0 B remain available"));
}

/// Sibling reservations of one consumer are checked one by one.
#[test]
fn siblings_are_checked_separately() {
    let pool = pool();
    let a = MemoryConsumer::new("a").with_can_spill(true).register(&pool);
    a.try_grow(100).unwrap();
    let sibling = a.new_empty();
    sibling.try_grow(100).unwrap();
    println!("limit 100, one consumer, reserved {}", pool.reserved());
    assert_eq!(pool.reserved(), 200);
}

/// The divisor: a registration that holds nothing lowers the share.
#[test]
fn idle_registration_lowers_the_share() {
    let pool = pool();
    let a = MemoryConsumer::new("a").with_can_spill(true).register(&pool);
    let idle = MemoryConsumer::new("idle").with_can_spill(true).register(&pool);
    let err = a.try_grow(60).unwrap_err().to_string();
    println!("{err}");
    assert!(err.contains("50.0 B remain available"));
    assert_eq!(pool.reserved(), 0); // 100 bytes free, 60 refused
    drop(idle);
    a.try_grow(60).unwrap();
}

/// The numerator: memory held by a consumer that cannot spill is taken off
/// the limit before it is divided.
#[test]
fn unspillable_memory_lowers_the_share() {
    let pool = pool();
    let a = MemoryConsumer::new("a").with_can_spill(true).register(&pool);
    let b = MemoryConsumer::new("b").with_can_spill(true).register(&pool);
    a.try_grow(40).unwrap(); // share 100 / 2 = 50
    a.shrink(40);
    let merge = MemoryConsumer::new("merge").register(&pool); // cannot spill
    merge.try_grow(40).unwrap();
    // share (100 - 40) / 2 = 30: the same 40 bytes are now refused, with 60 free.
    let err = a.try_grow(40).unwrap_err().to_string();
    println!("{err}");
    assert!(err.contains("30.0 B remain available"));
    assert_eq!(pool.reserved(), 40);
    drop(b);
}

/// A request that cannot spill is checked against what is left of the pool.
#[test]
fn unspillable_request_sees_the_whole_pool() {
    let pool = pool();
    let a = MemoryConsumer::new("a").with_can_spill(true).register(&pool);
    let _idle = MemoryConsumer::new("idle").with_can_spill(true).register(&pool);
    a.try_grow(20).unwrap(); // the spillable share is 100 / 2 = 50
    let merge = MemoryConsumer::new("merge").register(&pool);
    merge.try_grow(70).unwrap(); // above the share, admitted: 80 bytes were free
    merge.try_grow(10).unwrap();
    let err = merge.try_grow(1).unwrap_err().to_string();
    println!("{err}");
    assert!(err.contains("0.0 B remain available"));
}
