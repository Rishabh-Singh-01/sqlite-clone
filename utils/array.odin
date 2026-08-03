package utils

contains_word :: proc(arr: []string, word: string) -> bool {
	for val in arr {
		if word == val {
			return true
		}
	}
	return false
}
