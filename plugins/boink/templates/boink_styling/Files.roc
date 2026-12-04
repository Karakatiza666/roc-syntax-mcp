import "tw.css" as tw_css : Str
import "logo.svg" as logo_bytes : List(U8)

Files :: [].{
	tw : Str
	tw = tw_css

	logo_svg : List(U8)
	logo_svg = logo_bytes
}
