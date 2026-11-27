using System.Threading.Tasks;

public static class Repro
{
    static Task? MaybeTask() => null;

    public static async Task AwaitTwice()
    {
        Task? t = MaybeTask();
        await t; // classic: CS8602, and t is not-null afterwards
        await t; // classic: no warning
    }

    public static async Task<bool> UseAfterAwait()
    {
        Task? t = MaybeTask();
        await t;
        return t.IsCompleted; // classic: no warning
    }
}
