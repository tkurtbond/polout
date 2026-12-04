class COUNTER
	-- a comment with "quotes"
	--@ @I { escaped into Lout }
inherit ANY redefine out end
feature
	count: INTEGER
	increment (by: INTEGER) is
		require positive: by > 0
		do
			count := count + by; s := "100%% sure%N"; c := '%''
			x := 1.5e3 /= 2 and then y <= 3 or else not z
		ensure count = old count + by
		end
end -- class COUNTER
