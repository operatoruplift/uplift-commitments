.PHONY: test lint fmt demo

export PATH := $(HOME)/.gno/bin:$(PATH)

test:
	gno test ./realms/commitments

lint:
	gno lint ./realms/commitments

fmt:
	gno fmt -w ./realms/commitments

demo:
	./demo/walkthrough.sh
