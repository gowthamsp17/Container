#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <sched.h>
#include <sys/wait.h>
#include <errno.h>
#include <string.h>

#define STACKSIZE (1024*1024)
#define errExit(msg)    do { perror(msg); exit(EXIT_FAILURE); } while (0)
static char child_stack[STACKSIZE];

struct clone_args {
	char **argv;
};

// child_exec is the func that will be executed as the result of clone
static int child_exec(void *stuff)
{
	struct clone_args *args = (struct clone_args *)stuff;
//	printf("New all ns %s\n",args->argv[0]);
//	int i=0;
//	for ( i=0 ;i<4;i++){
//		printf("args %s\n",args->argv[i]);
//	}
	if (execvp(args->argv[0], args->argv) != 0) {
		printf("execvp fails ?");
		fprintf(stderr, "failed to execvp argments %s\n",
				strerror(errno));
		exit(-1);
	}
	exit(EXIT_FAILURE);
}
int main(int argc, char **argv)
{
	struct clone_args args;
	args.argv = &argv[1];

	//int clone_flags = CLONE_NEWNS|CLONE_NEWUTS|CLONE_NEWNET|CLONE_NEWPID|CLONE_NEWUSER|SIGCHLD;
	int clone_flags = CLONE_NEWNS|CLONE_NEWUTS|CLONE_NEWNET|CLONE_NEWPID|CLONE_NEWIPC|SIGCHLD;
	printf("cloning with CLONE_NEWNS|CLONE_NEWUTS|CLONE_NEWNET|CLONE_NEWPID|CLONE_NEWIPC| \n");
	// process returning it's pid
	pid_t pid =
		clone(child_exec, child_stack + STACKSIZE, clone_flags, &args);
	printf("pid is %d\n",pid);
	//	fprintf(stderr,"Error %d\n",strerror(pid));
	if (pid < 0) {
		fprintf(stderr, "clone failed%s\n", strerror(errno));
		exit(EXIT_FAILURE);
	}
	if (waitpid(pid, NULL, 0) == -1) {
		fprintf(stderr, "failed to wait pid %d\n", pid);
		exit(EXIT_FAILURE);
	}
	printf("Completed waitpid...");
	exit(EXIT_SUCCESS);
}
