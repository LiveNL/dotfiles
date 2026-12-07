### dotfiles
Mostly for inspiration, requires (probably...) some manual installation at the moment. 

<img width="1271" alt="dotfiles" src="https://user-images.githubusercontent.com/5443727/229241336-be4636ff-1018-4088-af2b-e49684a65581.png">

Spotify tmux code: https://github.com/LiveNL/spotify-tmux-applescript

Write-up: [Dotfiles](https://jordiwippert.nl/posts/2023-04-01-dotfiles/)

### Other useful settings:
##### Keyboard speed
https://apple.stackexchange.com/questions/10467/how-to-increase-keyboard-key-repeat-rate-on-os-x
```
defaults write -g InitialKeyRepeat -int 10 # normal minimum is 15 (225 ms)
defaults write -g KeyRepeat -int 1 # normal minimum is 2 (30 ms)
```
