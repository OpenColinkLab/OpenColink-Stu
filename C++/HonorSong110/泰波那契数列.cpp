#include<stdio.h>
int main()
{
	int n;
	scanf("n = %d",&n);
	if(n==0)
	{
		printf("0\n");
	}
	else if(n==1||n==2)
	{
		printf("1/n");
	}
	else
	{
		int a=0,b=1,c=1;
		int k;
		for(int i=3;i<=n;i++)
		{
			k=a+b+c;
			a=b;
			b=c;
			c=k;
		}
		printf("%d\n",c);
	}
	return 0;
}
