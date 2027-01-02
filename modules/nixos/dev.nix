# Compilers and language servers.
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    gnumake
    gcc
    pkg-config
    clang-tools
    lua-language-server
    tinymist
    emmet-language-server

    nil
    vscode-langservers-extracted
    typescript-language-server
  ];
}
