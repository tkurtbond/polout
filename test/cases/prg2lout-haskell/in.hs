module Main where
-- a line comment
{- a block comment
   {- nested -} still comment -}
{-@ @I { escaped block } -}
--@ @B { escaped line }
import Data.List (sort)
data T a = L | N (T a) a (T a) deriving (Show, Eq)
f :: Int -> Int
f x | x <= 0 = 0
    | otherwise = x * 2 + 0x1F `div` 3
main = do { putStrLn "hi \"there\"\n"; print ('a', '\'', 1.5e-3) }
g xs = [x' | x' <- xs, x' /= 0] ++ map (\y -> y >>= return) xs
