///|
fn is_drive_letter(code : Int32) -> Bool {
  (65 <= code && code <= 90) || (97 <= code && code <= 122)
}

///|
fn path_slash_from(path : String, start : Int32) -> Int32 {
  guard start < path.length() else { return path.length() }
  match path.unsafe_view(start~, end=path.length()).find_code_unit(47) {
    Some(index) => start + index
    None => path.length()
  }
}

///|
fn path_root_length(path : String) -> Int32 {
  let first = code_unit(path, 0)
  let second = code_unit(path, 1)
  if first == 47 {
    if second != 47 {
      return 1
    }
    return (path_slash_from(path, 2) + 1).min(path.length())
  }
  if is_drive_letter(first) && second == 58 {
    if code_unit(path, 2) == 47 {
      return 3
    }
    if path.length() == 2 {
      return 2
    }
  }
  guard path.find("://") is Some(scheme_end) else { return 0 }
  let authority_start = scheme_end + 3
  let authority_end = path_slash_from(path, authority_start)
  if authority_end == path.length() {
    return authority_end
  }
  let authority = path.unsafe_view(start=authority_start, end=authority_end)
  if scheme_end == 4 &&
    path.has_prefix("file") &&
    (authority.is_empty() || authority == "localhost") &&
    is_drive_letter(code_unit(path, authority_end + 1)) {
    let volume_end = match code_unit(path, authority_end + 2) {
      58 => authority_end + 3
      37 if code_unit(path, authority_end + 3) == 51 &&
        (
          code_unit(path, authority_end + 4) == 65 ||
          code_unit(path, authority_end + 4) == 97
        ) => authority_end + 5
      _ => -1
    }
    if volume_end == path.length() {
      return volume_end
    }
    if code_unit(path, volume_end) == 47 {
      return volume_end + 1
    }
  }
  authority_end + 1
}

///|
fn has_relative_path_segments(path : String) -> Bool {
  path.contains("//") ||
  path.contains("/./") ||
  path.contains("/../") ||
  path.has_prefix("./") ||
  path.has_prefix("../") ||
  path.has_suffix("/.") ||
  path.has_suffix("/..") ||
  path == "." ||
  path == ".."
}

///|
// Follow TypeScript's normalizePath reduction, including its handling of
// repeated separators at a root and parent traversal after a relative prefix.
fn normalize_source_file_name(file_name : String) -> String {
  let path = if file_name.contains("\\") {
    file_name.replace_all(old="\\", new="/")
  } else {
    file_name
  }
  if !has_relative_path_segments(path) {
    return path
  }
  let simple = path.replace_all(old="/./", new="/")
  let simple = if simple.has_prefix("./") {
    slice_text(simple, 2, simple.length())
  } else {
    simple
  }
  if !has_relative_path_segments(simple) {
    return simple
  }

  let length = path.length()
  let root_end = path_root_length(path)
  let root = slice_text(path, 0, root_end)
  let mut normalized = None
  let mut index = root_end
  let mut kept_end = root_end
  let mut has_component = root_end != 0
  while index < length {
    let segment_start = index
    while code_unit(path, index) == 47 && index + 1 < length {
      index += 1
    }
    if index > segment_start && normalized is None {
      normalized = Some(slice_text(path, 0, (segment_start - 1).max(0)))
    }
    let segment_end = path_slash_from(path, index + 1)
    let segment = path.unsafe_view(start=index, end=segment_end)
    if segment == "." {
      if normalized is None {
        normalized = Some(slice_text(path, 0, kept_end))
      }
    } else if segment == ".." {
      match normalized {
        Some(prefix) if !has_component =>
          normalized = Some(
            prefix + (if prefix.length() == root_end { ".." } else { "/.." }),
          )
        None if !has_component => kept_end = index + 2
        Some(prefix) => {
          let prefix = match prefix.rev_find_code_unit(47) {
            Some(slash) =>
              slice_text(prefix, 0, slash.max(root_end).min(prefix.length()))
            None => root
          }
          normalized = Some(prefix)
          if prefix.length() == root_end {
            has_component = root_end != 0
          }
        }
        None => {
          let end = if kept_end < 2 {
            kept_end
          } else {
            let prefix = path.unsafe_view(start=0, end=kept_end - 1)
            prefix.rev_find_code_unit(47).unwrap_or(-1).max(root_end)
          }
          normalized = Some(slice_text(path, 0, end))
        }
      }
    } else {
      has_component = true
      match normalized {
        Some(prefix) => {
          let separator = if prefix.length() == root_end { "" } else { "/" }
          normalized = Some(prefix + separator + segment.to_owned())
        }
        None => kept_end = segment_end
      }
    }
    index = segment_end + 1
  }
  let trailing_slash = path.has_suffix("/")
  let reduced = match normalized {
    Some(result) => result
    None if trailing_slash && length > root_end =>
      slice_text(path, 0, length - 1)
    None => path
  }
  if trailing_slash && !reduced.is_empty() && !reduced.has_suffix("/") {
    reduced + "/"
  } else {
    reduced
  }
}
