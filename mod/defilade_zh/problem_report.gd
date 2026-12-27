extends RefCounted
## What a player can send when something fails. It is shown first and nothing is ever sent from here.

const ISSUES := "https://github.com/MegaStartBlue/defilade-es-info/issues/new"
const LONGEST := 220  # of each problem
const LONGEST_ADDRESS := 7000  # GitHub refuses pages with a much longer one


static func text(game: String, mod: String, modules: Array[String], problems: Array[String]) -> String:
	var lines: Array[String] = [
		"Defilade Español + Info %s" % mod,
		"Defilade %s" % game,
		"Módulos activos: %s" % ("ninguno" if modules.is_empty() else ", ".join(modules)),
	]
	if problems.is_empty():
		lines.append("Fallos del mod en esta sesión: ninguno detectado")
	else:
		lines.append("Fallos del mod en esta sesión:")
		for problem in problems:
			lines.append("- " + without_private(problem).left(LONGEST))
	return "\n".join(lines)


static func issue_address(report: String) -> String:
	var lines := ("Qué ha pasado y qué estabas haciendo:\n\n\n\n---\n%s" % report).split("\n")
	var address := ""
	while address == "" or address.length() > LONGEST_ADDRESS:  # the last problems are the ones left out
		address = "%s?title=%s&body=%s" % [ISSUES, "Fallo: ".uri_encode(), "\n".join(lines).uri_encode()]
		lines.resize(lines.size() - 1)
	return address


## A report is public: folders of the computer and the name of its user stay out.
static func without_private(line: String, user: String = OS.get_environment("USERNAME")) -> String:
	var folders := RegEx.create_from_string("(?i)(?:[a-z]:|\\\\\\\\)[\\\\/][^\"'<>|*?\\n]*[\\\\/]")
	var clean := folders.sub(line, "", true)
	return clean if user.length() < 3 else clean.replacen(user, "…")
