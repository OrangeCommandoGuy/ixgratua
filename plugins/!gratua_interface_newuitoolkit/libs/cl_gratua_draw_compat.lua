ix.gratuaDraw = ix.gratuaDraw or {}

function ix.gratuaDraw.TitleText(text, dist, font, x, y, color, backColor, xAlign, bNoDisableClipping)
	if (isbool(bNoDisableClipping)) then
		bNoDisableClipping = !bNoDisableClipping
	else
		bNoDisableClipping = true
	end

	local clipping = DisableClipping(bNoDisableClipping)
	draw.DrawText(text, font, x + dist, y - dist, backColor, xAlign)
	DisableClipping(clipping)

	draw.DrawText(text, font, x, y, color, xAlign)
end
