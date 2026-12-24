-- SPDX-License-Identifier: MPL-2.0
-- Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
||| ABI Layout Verification
|||
||| This module provides formal proofs about memory layout, alignment,
||| and padding for C-compatible structs.

module Abi.Layout

import Abi.Types
import Data.Nat
import Data.Nat.Division
import Data.So
import Data.Vect
import Syntax.PreorderReasoning

%default total

--------------------------------------------------------------------------------
-- Alignment Invariants
--------------------------------------------------------------------------------

||| Predicate: n divides m
public export
data Divides : (n, m : Nat) -> Type where
  MkDivides : (k : Nat) -> (0 prf : m = k * n) -> Divides n m

||| Implementation of divides for common sizes
public export
div8_24 : Divides 8 24
div8_24 = MkDivides 3 Refl

public export
div4_0 : Divides 4 0
div4_0 = MkDivides 0 Refl

public export
div8_8 : Divides 8 8
div8_8 = MkDivides 1 Refl

public export
div8_16 : Divides 8 16
div8_16 = MkDivides 2 Refl

||| The padding for a given remainder.
public export
padFrom : (remainder, alignment : Nat) -> Nat
padFrom Z _ = 0
padFrom (S r) alignment = alignment `minus` S r

||| The padding that brings an offset up to the next alignment boundary.
public export
paddingFor : (offset : Nat) -> (alignment : Nat) -> Nat
paddingFor offset 0 = 0
paddingFor offset (S k) = padFrom (modNatNZ offset (S k) SIsNonZero) (S k)

||| Align a size up to the next multiple of alignment
public export
alignUp : (size : Nat) -> (alignment : Nat) -> Nat
alignUp size alignment =
  size + paddingFor size alignment

padFromCompletes : (r, q, a : Nat) -> LT r a -> Divides a ((r + q * a) + padFrom r a)
padFromCompletes Z q a _ = MkDivides q (plusZeroRightNeutral (q * a))
padFromCompletes (S r) q a below = MkDivides (S q) (Calc $
  |~ (S r + q * a) + (a `minus` S r)
  ~~ (q * a + S r) + (a `minus` S r)   ...(cong (+ (a `minus` S r)) (plusCommutative (S r) (q * a)))
  ~~ q * a + (S r + (a `minus` S r))   ...(sym (plusAssociative (q * a) (S r) (a `minus` S r)))
  ~~ q * a + ((a `minus` S r) + S r)   ...(cong (q * a +) (plusCommutative (S r) (a `minus` S r)))
  ~~ q * a + a                         ...(cong (q * a +) (plusMinusLte (S r) a (lteSuccLeft below)))
  ~~ a + q * a                         ...(plusCommutative (q * a) a))

||| Rounding up always lands on a multiple of the alignment, for every size and every non-zero alignment.
export
alignUpDivides : (size, k : Nat) -> Divides (S k) (alignUp size (S k))
alignUpDivides size k =
  replace {p = \n => Divides (S k) (n + padFrom (modNatNZ size (S k) SIsNonZero) (S k))}
    (sym (DivisionTheorem size (S k) SIsNonZero SIsNonZero))
    (padFromCompletes (modNatNZ size (S k) SIsNonZero) (divNatNZ size (S k) SIsNonZero) (S k)
      (boundModNatNZ size (S k) SIsNonZero))

--------------------------------------------------------------------------------
-- Struct Model
--------------------------------------------------------------------------------

||| Representation of a single field in a struct
public export
record Field where
  constructor MkField
  name : String
  offset : Nat
  size : Nat
  alignment : Nat

||| Valid memory layout for a C struct
public export
record StructLayout where
  constructor MkStructLayout
  {n : Nat}
  fields : Vect n Field
  totalSize : Nat
  alignment : Nat
  {auto 0 aligned : Divides alignment totalSize}

--------------------------------------------------------------------------------
-- Compliance Predicates
--------------------------------------------------------------------------------

||| Proof that all fields in a struct are correctly aligned
public export
data FieldsAligned : Vect n Field -> Type where
  NoFields : FieldsAligned []
  ConsField :
    (f : Field) ->
    (rest : Vect n Field) ->
    (0 prf : Divides f.alignment f.offset) ->
    FieldsAligned rest ->
    FieldsAligned (f :: rest)

||| Predicate: Struct is C-ABI compliant
public export
data CABICompliant : StructLayout -> Type where
  CABIOk : (l : StructLayout) ->
           (0 prf : FieldsAligned l.fields) ->
           CABICompliant l

--------------------------------------------------------------------------------
-- Example and Proofs
--------------------------------------------------------------------------------

||| Example: struct { int32_t x; int64_t y; double z; }
||| On 64-bit Linux, this should have size 24, alignment 8.
public export
exampleLayout : StructLayout
exampleLayout =
  MkStructLayout
    [ MkField "x" 0 4 4     -- Bits32 at offset 0
    , MkField "y" 8 8 8     -- Bits64 at offset 8 (4 bytes padding)
    , MkField "z" 16 8 8    -- Double at offset 16
    ]
    24  -- Total size: 24 bytes
    8   -- Alignment: 8 bytes
    {aligned = div8_24}

||| Proof that example layout is valid
public export
exampleLayoutValid : CABICompliant Abi.Layout.exampleLayout
exampleLayoutValid = CABIOk Abi.Layout.exampleLayout (
  ConsField (MkField "x" 0 4 4) _ div4_0 (
  ConsField (MkField "y" 8 8 8) _ div8_8 (
  ConsField (MkField "z" 16 8 8) _ div8_16 (
  NoFields))))
