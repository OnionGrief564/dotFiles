# git aliases
function git_status_short { & git status -sb @args }
Set-Alias gst git_status_short -Force -Option AllScope

function git_push { & git push @args }
Set-Alias gp git_push -Force -Option AllScope

function git_pull { & git pull @args }
Set-Alias gl git_pull -Force -Option AllScope

function git_diff { & git diff @args }
Set-Alias gd git_diff -Force -Option AllScope

function git_add { & git add @args }
Set-Alias ga git_add -Force -Option AllScope

function git_commit_all_message { & git commit -am @args }
Set-Alias gcam git_commit_all_message -Force -Option AllScope

# misc
Set-Alias vim nvim -Force -Option AllScope

function last_vim { & nvim -c 'norm `0' @args }
Set-Alias lvim last_vim -Force -Option AllScope

Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Chord Ctrl+k -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
Set-PSReadLineKeyHandler -Chord Ctrl+J -Function HistorySearchForward
Set-PSReadLineKeyHandler -Key Tab -Function Complete

if (Get-Command jj -ErrorAction SilentlyContinue) {
    # nosemgrep: powershell-invoke-expression -- jj emits the completion script
    (& jj util completion power-shell | Out-String) | Invoke-Expression
}

if (Get-Module -ListAvailable -Name posh-git) {
    Import-Module posh-git
}
