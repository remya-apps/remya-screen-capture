use anyhow::{Context, Result, ensure};
use std::process::Command;
use std::time::Duration;

pub(crate) fn suspended<T>(capture: impl FnOnce() -> Result<T>) -> Result<T> {
    let response = hyprctl(&[
        "repl",
        r#"local shader = hl.get_config('decoration.screen_shader')
if type(shader) ~= 'string' then return 'unknown shader' end
local nohw = hl.get_config('cursor.no_hardware_cursors')
local force = type(nohw) == 'number' and nohw ~= 0
if shader ~= '' then
  hl.config({decoration = {screen_shader = '[[EMPTY]]'}})
end
if force then
  hl.config({cursor = {no_hardware_cursors = 0}})
  -- The cursor backend is only re-evaluated when the pointer moves.
  local p = hl.get_cursor_pos()
  hl.dispatch(hl.dsp.cursor.move({x = p.x, y = p.y}))
end
return 'shader:' .. (shader:gsub('.', function(c) return string.format('%02x', c:byte()) end)) .. ':' .. (force and tostring(math.floor(nohw)) or '-')"#,
    ])?;
    let (hex, nohw) = parse_response(&response)?;

    // Hyprland redraws the whole output for every new screencopy client, so
    // a capture requested after the switch never contains the software cursor.
    // Recording and scrolling in Dart still wait because they read later frames.
    let result = capture();
    if hex.is_empty() && nohw.is_none() {
        return result;
    }

    let cursor = nohw.map_or_else(|| "nil".to_owned(), |value| value.to_string());
    let restore = hyprctl(&[
        "eval",
        &format!(
            r#"if '{hex}' ~= '' and hl.get_config('decoration.screen_shader') == '' then
  local shader = ('{hex}'):gsub('..', function(pair) return string.char(tonumber(pair, 16)) end)
  hl.config({{decoration = {{screen_shader = shader}}}})
end
if {cursor} and hl.get_config('cursor.no_hardware_cursors') == 0 then
  hl.config({{cursor = {{no_hardware_cursors = {}}}}})
  local p = hl.get_cursor_pos()
  hl.dispatch(hl.dsp.cursor.move({{x = p.x, y = p.y}}))
end"#,
            nohw.unwrap_or(0)
        ),
    ]);
    result.and_then(|value| {
        restore?;
        Ok(value)
    })
}

fn parse_response(response: &str) -> Result<(&str, Option<u32>)> {
    const ERROR: &str = "Could not read the current screen shader.";
    let (hex, cursor) = response
        .trim()
        .strip_prefix("shader:")
        .and_then(|rest| rest.split_once(':'))
        .context(ERROR)?;
    ensure!(
        hex.len().is_multiple_of(2)
            && hex
                .bytes()
                .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b)),
        ERROR
    );
    let cursor = if cursor == "-" {
        None
    } else {
        ensure!(cursor.bytes().all(|b| b.is_ascii_digit()), ERROR);
        Some(cursor.parse().context(ERROR)?)
    };
    Ok((hex, cursor))
}

pub(crate) fn hyprctl(arguments: &[&str]) -> Result<String> {
    let mut command = Command::new("hyprctl");
    command.args(arguments);
    let output = crate::process::capture(command, Duration::from_secs(3))
        .context("Could not run hyprctl")?;
    ensure!(output.status.success(), "Could not read Hyprland state");
    Ok(String::from_utf8(output.stdout)?)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_suspend_response() -> Result<()> {
        assert_eq!(parse_response("shader::-\n")?, ("", None));
        assert_eq!(parse_response("shader:2f61:2")?, ("2f61", Some(2)));
        for malformed in [
            "unknown shader",
            "shader:2f6:2",
            "shader:gg:-",
            "shader::",
            "shader::+2",
            "shader::-:",
        ] {
            assert!(parse_response(malformed).is_err());
        }
        Ok(())
    }
}
