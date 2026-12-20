ZSH_PLUGIN_ROOT="/home/maru/.oh-my-zsh/custom/plugins"

if [[ ! -d $ZSH_PLUGIN_ROOT/zsh-autosuggestions ]]; then
  git clone https://github.com/zsh-users/zsh-autosuggestions $ZSH_PLUGIN_ROOT/zsh-autosuggestions
fi

if [[ ! -d $ZSH_PLUGIN_ROOT/zsh-completions ]]; then
  git clone https://github.com/zsh-users/zsh-completions.git $ZSH_PLUGIN_ROOT/zsh-completions
fi

if [[ ! -d $ZSH_PLUGIN_ROOT/artisan ]]; then
	git clone https://github.com/jessarcher/zsh-artisan.git $ZSH_PLUGIN_ROOT/artisan
fi


if [[ ! -d $ZSH_PLUGIN_ROOT/zsh-syntax-highlighting ]]; then
  git clone https://github.com/zsh-users/zsh-syntax-highlighting.git $ZSH_PLUGIN_ROOT/zsh-syntax-highlighting
fi


ZSH_THEME="robbyrussell"
# ZSH_THEME=wedisagree
# ZSH_THEME="refined"

plugins=(
    git
    colored-man-pages
    command-not-found
    last-working-dir
    zsh-autosuggestions
    zsh-syntax-highlighting
    artisan
    # ripgrep
    zsh-completions
)
# Before compinit, so it picks up completions that user-installed tools (e.g. sentry) put here
fpath=(~/.local/share/zsh/site-functions $fpath)
autoload -U compinit && compinit
source $ZSH/oh-my-zsh.sh

COMPLETION_WAITING_DOTS="false"
bindkey '^ ' autosuggest-execute
HYPHEN_INSENSITIVE="true"


function ysong {
	yt-dlp --extract-audio --audio-format mp3 --audio-quality 0 $@
}

function config {
	if [[ ! -z $1 ]]; then
		selected="$XDG_CONFIG_HOME/$1"
		if [[ -d $selected ]]; then
			cd $selected
			return
		else
			echo "Config folder '$1' does not exist."
			return
		fi

	fi
	selected=`fd --type directory --type symlink --max-depth 1 --base-directory $XDG_CONFIG_HOME | fzf --prompt='Select a Project: '`


	if [[ -z $selected ]]; then
		return
	fi

	cd $XDG_CONFIG_HOME/$selected

}


function k8-once { 
	kubectl delete pod/tmp;
	kubectl run tmp --rm -it \
		--overrides='{"spec":{"imagePullSecrets":[{"name":"my-docker-credentials"}]}}' \
		--image="registry.gitlab.com/itlabgr/${1}:latest" -- $2
}

function project {
	if [[ ! -z $1 ]]; then
		selected="$WORK_DIRECTORY/$1"
		if [[ -d $selected ]]; then
			cd $selected
			return
		else
			echo "Project '$1' does not exist."
			return
		fi

	fi
	selected=`fd --type directory --max-depth 1 --base-directory $WORK_DIRECTORY | fzf --prompt='Select a Project: '`

	if [[ -z $selected ]]; then
		return
	fi

	cd $WORK_DIRECTORY/$selected
}

function mkcd {
    if [[ $# -ne 1 ]]; then
        echo "error: no name."
        return 1
    fi

    mkdir -p $1 && cd $1
}

function google {
    xdg-open "https://google.com/search?q=$@"
}


function cluster {
	selected=`kubectl config get-contexts -o name| fzf --prompt='Select a Cluster: '`
	kubectl config use-context $selected
	echo "using $selected"
}

function kubessh {
    namespace=$2
    if [[ -z $2 ]]; then
        namespace='default'
    fi

	if [[ $1 == 'payment-gateway-dev' ]]; then
    kubectl --context=zeus -n $namespace exec -ti deploy/$1  -- bash
	else
    kubectl -n $namespace exec -ti deploy/$1  -- bash
	fi
}

function note {
	if [ -z "$@" ]; then
		echo "Usage: note [notes to save]"
		return 1;
	fi

    echo "$@" >> $NOTES
}

function notes {
    if [ -f $NOTES ]; then
        less -n20 $NOTES
    else
        echo "Notes are empty"
    fi
}

function editnotes {
	$EDITOR $NOTES
}

function clearnotes {
    rm $NOTES
}

alias p='paru'
alias df='dysk'
alias stopred='systemctl --user stop redshift.service'
alias cl='clear; fastfetch'
alias vim='nvim'
alias v='nvim'
alias ve='nvim /tmp/$(uuidgen)'
alias sv='sudo nvim'
alias open='xdg-open'
alias sudo='sudo -E '
alias rtheme='theme --random'
alias starwars='telnet towel.blinkenlights.nl'
alias pf='XDEBUG_SESSION=1 php artisan test --filter' # enable xdebug when selecting a specific test
alias gs='git status'
alias gP='git pull';
alias k8='kubectl'
alias k8-proxy='xdg-open "http://localhost:8001/api/v1/namespaces/kubernetes-dashboard/services/https:kubernetes-dashboard:/proxy/#/overview?namespace=default" & kubectl proxy'
alias a='php artisan'
alias tinker='php artisan tinker'
alias ls='lsd'
alias j='just'
alias dn='dotnet'
alias e64='base64'
alias d64='base64 -d'
alias grep='rg'
alias ra='ranger'
alias c='code .'
alias xclip='xclip -selection clipboard'
alias mysql='mariadb'
alias proj='project'
alias conf='config'
alias techcom='kubectl exec -ti deployment/bc-social-alpha -- php artisan techcom'
alias flutter='fvm flutter'
alias dart='fvm dart'
alias sync='git stash && git pull --rebase && git push && git stash apply'

# fastfetch

if [[ -f ~/.fzf.zsh ]]; then
  source ~/.fzf.zsh
else
	echo "Generating fzf zsh completions..."
	fzf --zsh > ~/.fzf.zsh
fi

autoload -Uz compinit
zstyle ':completion:*' menu select
fpath+=~/.zfunc

[[ -f /home/maru/.config/.dart-cli-completion/zsh-config.zsh ]] && . /home/maru/.config/.dart-cli-completion/zsh-config.zsh || true
if [[ ! $SSH_CLIENT ]]; then
	fastfetch
fi
