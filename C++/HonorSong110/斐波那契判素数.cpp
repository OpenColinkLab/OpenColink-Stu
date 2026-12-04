#include<stdio.h>
#include<math.h>
long long fib(int n)
{
	if(n==1||n==2)
	{
		return 1;
	}
	long long a=1,b=a,m;
	for(int i=2;i<n;i++)
	{
		m=a+b;
		a=b;
		b=m;
	}
	return m;
}
int Prime(int t)
{
	if(t<=1)
	{
		return 0;
	}
	for(int i=2;i<=sqrt(t);i++)
	{
		if(t%i==0)
		{
			return 0;
		}
	}
	return 1; 
}
int main()
{
	int n;
	scanf("%d",&n);
	int k=fib(n);
	int u=Prime(k);
	if(u==1)
	{
		printf("yes");
	}
	else
	{
		printf("%lld",k);
	}
	return 0;
}
