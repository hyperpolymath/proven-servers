-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
--
-- DHCP.Lease: Lease duration bounds and address pool invariants.
--
-- This module defines witness types, and proofs about them, for:
--   - Lease durations: between 60s and 365 days
--   - Address allocation: the slot is Available, and no lease in the table
--     that is not Available holds the same address
--   - Pool indices: smaller than the pool size
--   - Lease renewal: the new duration does not exceed the maximum
--
-- They are statements about Idris values. The Zig FFI does its own runtime
-- checks; nothing here is a proof about the Zig code.

module DHCP.Lease

import Data.List.Elem
import Data.Nat
import DHCPABI.Layout
import DHCPABI.Transitions

%default total

-- ============================================================================
-- Lease duration bounds (RFC 2131 Section 3.3)
-- ============================================================================

||| Minimum lease duration in seconds (60 seconds = 1 minute).
||| RFC 2131 does not mandate a minimum, but we enforce one to prevent
||| degenerate churn that would overwhelm the lease table.
public export
minLeaseDuration : Nat
minLeaseDuration = 60

||| Maximum lease duration in seconds (31536000 = 365 days).
||| RFC 2131 uses a 32-bit seconds field, but we cap at 1 year
||| to prevent accidental permanent allocations.
public export
maxLeaseDuration : Nat
maxLeaseDuration = 31536000

||| Proof witness that a duration lies between two bounds, both included.
||| The bounds are parameters because the compiler does not finish checking a
||| constructor whose type mentions a number as large as maxLeaseDuration.
public export
data DurationWithin : (lo : Nat) -> (hi : Nat) -> (secs : Nat) -> Type where
  ||| A duration is valid iff lo <= secs <= hi.
  MkValidLeaseDuration : {0 lo, hi, secs : Nat}
                      -> LTE lo secs
                      -> LTE secs hi
                      -> DurationWithin lo hi secs

||| Proof witness that a lease duration is within valid bounds:
||| minLeaseDuration <= secs <= maxLeaseDuration.
||| @secs The proposed duration in seconds.
public export
ValidLeaseDuration : (secs : Nat) -> Type
ValidLeaseDuration = DurationWithin DHCP.Lease.minLeaseDuration DHCP.Lease.maxLeaseDuration

||| Proof that zero is not a valid lease duration.
public export
zeroNotValid : ValidLeaseDuration 0 -> Void
zeroNotValid (MkValidLeaseDuration lte_min _) = absurd lte_min

||| Proof that the minimum duration (60s) is valid.
public export
minDurationValid : ValidLeaseDuration DHCP.Lease.minLeaseDuration
minDurationValid = MkValidLeaseDuration reflexive (lteAddRight 60 {m = 31535940})

||| Every duration below the minimum is rejected.
public export
belowMinNotValid : {secs : Nat} -> LT secs DHCP.Lease.minLeaseDuration -> ValidLeaseDuration secs -> Void
belowMinNotValid below (MkValidLeaseDuration atLeast _) =
  succNotLTEpred (transitive below atLeast)

||| Every duration above the maximum is rejected.
public export
aboveMaxNotValid : {secs : Nat} -> LT DHCP.Lease.maxLeaseDuration secs -> ValidLeaseDuration secs -> Void
aboveMaxNotValid above (MkValidLeaseDuration _ atMost) =
  succNotLTEpred (transitive above atMost)

-- ============================================================================
-- Address pool capacity
-- ============================================================================

||| Maximum number of leases in a single address pool.
public export
maxPoolSize : Nat
maxPoolSize = 256

||| Proof witness that a pool index is within bounds.
public export
data ValidPoolIndex : (idx : Nat) -> (poolSize : Nat) -> Type where
  MkValidPoolIndex : LT idx poolSize -> ValidPoolIndex idx poolSize

||| Proof that pool index 0 is valid for any non-empty pool.
public export
zeroIndexValid : {n : Nat} -> LT 0 (S n) -> ValidPoolIndex 0 (S n)
zeroIndexValid prf = MkValidPoolIndex prf

-- ============================================================================
-- Double-assignment prevention
-- ============================================================================

||| Proof witness that a lease slot is available for allocation.
||| This is the type-level analogue of checking LeaseState == Available.
public export
data SlotAvailable : (slot : LeaseState) -> Type where
  ||| Only a slot in the Available state has a witness.
  MkSlotAvailable : SlotAvailable Available

||| A lease table: the address each entry holds, and the state it is in.
public export
LeaseTable : Type
LeaseTable = List (Bits32, LeaseState)

||| Proof witness that an IP address is not currently assigned in the table:
||| every entry is either Available or holds a different address.
public export
data AddressNotAssigned : (addr : Bits32) -> (table : LeaseTable) -> Type where
  ||| No address is assigned in an empty table.
  NoLeases     : AddressNotAssigned addr []
  ||| An Available entry assigns nothing, whatever address it still records.
  EntryFree    : AddressNotAssigned addr rest
              -> AddressNotAssigned addr ((other, Available) :: rest)
  ||| An entry in any state is harmless if its address is a different one.
  EntryDiffers : Not (addr = other)
              -> AddressNotAssigned addr rest
              -> AddressNotAssigned addr ((other, st) :: rest)

||| Combined allocation precondition: slot is available AND address is not
||| assigned elsewhere.
public export
data CanAllocateAddress : (slot : LeaseState) -> (addr : Bits32)
                       -> (table : LeaseTable) -> Type where
  MkCanAllocateAddress : SlotAvailable slot -> AddressNotAssigned addr table
                      -> CanAllocateAddress slot addr table

||| No double assignment: an address held by an entry that is not Available
||| has no AddressNotAssigned witness.
public export
assignedNotFree : Elem (addr, st) table -> Not (st = Available)
               -> AddressNotAssigned addr table -> Void
assignedNotFree Here         busy (EntryFree _)         = busy Refl
assignedNotFree Here         _    (EntryDiffers diff _) = diff Refl
assignedNotFree (There later) busy (EntryFree rest)      = assignedNotFree later busy rest
assignedNotFree (There later) busy (EntryDiffers _ rest) = assignedNotFree later busy rest

||| The same for the combined precondition.
public export
cannotAllocateAssigned : Elem (addr, st) table -> Not (st = Available)
                      -> CanAllocateAddress slot addr table -> Void
cannotAllocateAssigned held busy (MkCanAllocateAddress _ free) = assignedNotFree held busy free

-- ============================================================================
-- Lease renewal bounds
-- ============================================================================

||| Proof witness that a renewal duration does not exceed a maximum.
||| The remaining time is recorded but not constrained, because a renewal
||| replaces it (RFC 2131 Section 4.4.5).
public export
data RenewalWithin : (hi : Nat) -> (currentRemaining : Nat) -> (extension : Nat) -> Type where
  MkValidRenewal : {0 hi, cur, ext : Nat} -> LTE ext hi -> RenewalWithin hi cur ext

||| Proof witness that a renewal duration is valid: the new duration cannot
||| exceed maxLeaseDuration.
public export
ValidRenewal : (currentRemaining : Nat) -> (extension : Nat) -> Type
ValidRenewal = RenewalWithin DHCP.Lease.maxLeaseDuration

-- ============================================================================
-- T1/T2 timer relationships (RFC 2131 Section 4.4.5)
-- ============================================================================

||| T1 (renewal timer) defaults to 0.5 * lease duration.
||| T2 (rebinding timer) defaults to 0.875 * lease duration.
||| The witness requires only the order T1 < T2 < lease duration, not the
||| default ratios.
public export
data ValidTimers : (t1 : Nat) -> (t2 : Nat) -> (leaseDuration : Nat) -> Type where
  MkValidTimers : {t1, t2, ld : Nat}
                -> LT t1 t2
                -> LT t2 ld
                -> ValidTimers t1 t2 ld

-- ============================================================================
-- Lease state transition with duration context
-- ============================================================================

||| A lease state change that carries its duration proof.
||| This bundles the lease lifecycle transition (from Layout/Transitions)
||| with the duration validity proof, so that a value of this type cannot be
||| built for a duration outside the bounds.
public export
data LeaseBindWithin : (lo : Nat) -> (hi : Nat) -> Type where
  ||| Bind a lease with a verified duration.
  MkLeaseBind : (secs : Nat)
              -> DurationWithin lo hi secs
              -> ValidLeaseTransition Offered Bound
              -> LeaseBindWithin lo hi

||| A lease bound for a duration between minLeaseDuration and maxLeaseDuration.
public export
LeaseBind : Type
LeaseBind = LeaseBindWithin DHCP.Lease.minLeaseDuration DHCP.Lease.maxLeaseDuration

-- ============================================================================
-- Pool fullness
-- ============================================================================

||| Proof that the pool has at least one available slot.
public export
data PoolHasCapacity : (available : Nat) -> Type where
  MkPoolHasCapacity : LT 0 available -> PoolHasCapacity available

||| An empty pool (0 available) cannot allocate.
public export
emptyPoolCannotAllocate : PoolHasCapacity 0 -> Void
emptyPoolCannotAllocate (MkPoolHasCapacity prf) = absurd prf
