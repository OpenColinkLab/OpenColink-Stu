#include<stdio.h>
int main()
{
	int T;
	scanf("%d",&T);
	while(T--)
	{
		int n;
		int m=1;
		scanf("%d",&n);
		char s[10][10]={0};
		for(int i=0;i<n;i++)
		{
			for(int j=0;j<n;j++)
			{
				scanf("%d",&s[i][j]);
				if(i>j&&s[i][j]!=0)
					{
						m=0;
					}
			}
		}
	if(m==1)
		{
			printf("YES\n");
		}
	else
		{
			printf("NO\n");
		}
	}
	return 0;
}
