using System.Buffers.Binary;
using System.Numerics;
using System.Runtime.InteropServices;
using System.Text;

namespace CafeMode;

/// 채널마다 높이×너비짜리 판이 하나씩 있는 숫자 묶음
public sealed record Tensor(int Channels, int Height, int Width, float[] Values)
{
    public Tensor(int channels, int height, int width) : this(channels, height, width, new float[channels * height * width]) { }

    public int Area => Height * Width;
}

/// 얼굴 모델을 돌리는 작은 계산기. 모델 파일(ONNX)을 읽고, 이 앱의 두 모델에 나오는 연산만 셈한다.
/// 큰 꾸러미를 딸려 보내지 않고, 윈도우가 아닌 곳에서도 시험할 수 있게 직접 만들었다.
public sealed class Network
{
    private sealed class Node
    {
        public string Kind = "", Output = "";
        public List<string> Inputs = [];
        public Dictionary<string, long> Settings = [];
        public float Epsilon;

        // 볼 때마다 새로 만들지 않고 다시 쓰는 자리
        private Tensor? result;
        private float[] padded = [];

        public Tensor Room(int channels, int height, int width) =>
            result is { } old && (old.Channels, old.Height, old.Width) == (channels, height, width)
                ? old : result = new(channels, height, width);

        public float[] Padded(int length) => padded.Length == length ? padded : padded = new float[length];
    }

    private readonly List<Node> nodes = [];
    private readonly Dictionary<string, float[]> weights = [];
    private readonly Dictionary<string, Tensor> results = [];

    /// 셈한 결과를 이름으로 꺼낸다. 다음에 Run을 부르면 내용이 바뀐다.
    public float[] this[string name] => results[name].Values;

    public void Run(string name, Tensor input)
    {
        results[name] = input;
        foreach (var node in nodes) results[node.Output] = Compute(node, results[node.Inputs[0]]);
    }

    private Tensor Compute(Node node, Tensor x)
    {
        float[] Weight(int place) => weights[node.Inputs[place]];
        var bias = node.Inputs.Count == 3 ? Weight(2) : null;
        Tensor Same() => node.Room(x.Channels, x.Height, x.Width);
        switch (node.Kind)
        {
            case "Conv" when node.Settings["kernel_shape"] == 1:
                return Mix(node, x, Weight(1), bias);
            case "Conv":
                return Slide(node, x, Weight(1), bias);
            case "Gemm":
                return Join(node, x.Values, Weight(1), bias!);
            case "BatchNormalization":
                var (gain, shift, mean, spread) = (Weight(1), Weight(2), Weight(3), Weight(4));
                return Tune(x, Same(), channel =>
                {
                    var times = gain[channel] / MathF.Sqrt(spread[channel] + node.Epsilon);
                    return (times, shift[channel] - mean[channel] * times, 1);
                });
            case "Sub":
                return Tune(x, Same(), _ => (1, -Weight(1)[0], 1));
            case "Mul":
                return Tune(x, Same(), _ => (Weight(1)[0], 0, 1));
            case "Relu":
                return Tune(x, Same(), _ => (1, 0, 0));
            case "PRelu":
                return Tune(x, Same(), channel => (1, 0, Weight(1)[channel]));
            case "Sigmoid":
                return Fill(Same(), at => 1 / (1 + MathF.Exp(-x.Values[at])));
            case "Add":
                var other = results[node.Inputs[1]].Values;
                return Fill(Same(), at => x.Values[at] + other[at]);
            case "Transpose":
                // 채널끼리 모여 있던 것을 자리끼리 모이게 바꾼다.
                return Fill(Same(), at => x.Values[at % x.Channels * x.Area + at / x.Channels]);
            case "MaxPool":
                return Halve(x, node.Room(x.Channels, x.Height / 2, x.Width / 2));
            case "Resize":
                return Double(x, node.Room(x.Channels, x.Height * 2, x.Width * 2));
            case "Reshape" or "Flatten" or "Dropout":
                return x;
            default:
                throw new NotSupportedException(node.Kind);
        }
    }

    // MARK: 연산

    /// 1×1 합성곱. 셈의 거의 전부라서, 자리를 여러 칸씩 묶고 출력도 넷씩 한꺼번에 셈한다.
    private static Tensor Mix(Node node, Tensor x, float[] weights, float[]? bias)
    {
        var (inputs, outputs, area, lane) = (x.Channels, weights.Length / x.Channels, x.Area, Vector<float>.Count);
        var y = node.Room(outputs, x.Height, x.Width);
        var near = new Pair[inputs];
        for (var start = 0; start < area; start += lane * 2)
        {
            // 끝에서 모자라면 앞 묶음과 겹치게 잡는다. 출력이 넷이 안 될 때도 마지막 것을 되풀이한다.
            var from = Math.Min(start, area - lane * 2);
            for (var input = 0; input < inputs; input++) near[input] = Pair.Read(x.Values, input * area + from);
            for (var first = 0; first < outputs; first += 4)
            {
                int Output(int place) => Math.Min(first + place, outputs - 1);
                var (rowA, rowB, rowC, rowD) = (Output(0) * inputs, Output(1) * inputs, Output(2) * inputs, Output(3) * inputs);
                Pair a = default, b = default, c = default, d = default;
                for (var input = 0; input < near.Length; input++)
                {
                    var part = near[input];
                    a = a.Plus(part, weights[rowA + input]);
                    b = b.Plus(part, weights[rowB + input]);
                    c = c.Plus(part, weights[rowC + input]);
                    d = d.Plus(part, weights[rowD + input]);
                }
                void Write(Pair sum, int output) => sum.Write(y.Values, output * area + from, bias?[output] ?? 0);
                Write(a, Output(0));
                Write(b, Output(1));
                Write(c, Output(2));
                Write(d, Output(3));
            }
        }
        return y;
    }

    /// 자리 여러 칸을 한꺼번에 셈하는 묶음 둘
    private readonly record struct Pair(Vector<float> Left, Vector<float> Right)
    {
        public static Pair Read(float[] values, int at) => new(new(values, at), new(values, at + Vector<float>.Count));

        public Pair Plus(Pair part, float weight)
        {
            var times = new Vector<float>(weight);
            return new(Vector.MultiplyAddEstimate(part.Left, times, Left), Vector.MultiplyAddEstimate(part.Right, times, Right));
        }

        public void Write(float[] values, int at, float bias)
        {
            (Left + new Vector<float>(bias)).CopyTo(values, at);
            (Right + new Vector<float>(bias)).CopyTo(values, at + Vector<float>.Count);
        }
    }

    /// 3×3 합성곱. 채널마다 따로 하거나(group이 채널 수) 모든 채널을 섞는다.
    private static Tensor Slide(Node node, Tensor x, float[] weights, float[]? bias)
    {
        var step = (int)node.Settings["strides"];
        var isApart = node.Settings["group"] > 1;
        var (inputs, height, width) = (isApart ? 1 : x.Channels, x.Height / step, x.Width / step);
        var y = node.Room(weights.Length / 9 / inputs, height, width);

        // 둘레에 0을 한 칸씩 두른다. 두 칸씩 건너뛸 때는 짝수 칸과 홀수 칸을 나눠 담아서, 한 칸씩 갈 때처럼 이어 읽는다.
        var (line, half, lane) = (x.Width + 2, (x.Width + 2) / step, Vector<float>.Count);
        var plane = line * (x.Height + 2);
        var padded = node.Padded(x.Channels * plane + lane);
        for (var row = 0; row < x.Channels * x.Height; row++)
        {
            var from = x.Values.AsSpan(row * x.Width, x.Width);
            var to = padded.AsSpan(row / x.Height * plane + (row % x.Height + 1) * line, line);
            if (step == 1) from.CopyTo(to[1..]);
            else for (var column = 0; column < width; column++) (to[half + column], to[column + 1]) = (from[column * 2], from[column * 2 + 1]);
        }

        var places = new int[inputs * 9];
        for (var i = 0; i < places.Length; i++)
        {
            var (channel, down, right) = (i / 9, i % 9 / 3, i % 3);
            places[i] = channel * plane + down * line + right / step + right % step * half;
        }
        for (var output = 0; output < y.Channels; output++)
        {
            var kernel = weights.AsSpan(output * places.Length, places.Length);
            var corner = isApart ? output * plane : 0;
            for (var row = 0; row < height; row++)
            {
                for (var start = 0; start < width; start += lane)
                {
                    var column = Math.Max(0, Math.Min(start, width - lane));
                    var sum = new Vector<float>(bias?[output] ?? 0);
                    for (var i = 0; i < places.Length; i++)
                        sum = Vector.MultiplyAddEstimate(new(padded, corner + row * step * line + places[i] + column), new(kernel[i]), sum);
                    var to = (output * height + row) * width + column;
                    // 한 묶음(인텔은 8칸)보다 좁은 그림도 있다. 그때는 너비만큼만 적는다.
                    if (width >= lane) sum.CopyTo(y.Values, to);
                    else for (var i = 0; i < width; i++) y.Values[to + i] = sum[i];
                }
            }
        }
        return y;
    }

    /// 모든 숫자를 이어서 출력을 만든다.
    private static Tensor Join(Node node, float[] x, float[] weights, float[] bias) =>
        Fill(node.Room(bias.Length, 1, 1), output => bias[output] + Dot(x, weights.AsSpan(output * x.Length, x.Length)));

    /// 채널마다 정한 만큼 곱하고 더한 다음, 0보다 작은 값에만 기울기를 한 번 더 곱한다.
    private static Tensor Tune(Tensor x, Tensor y, Func<int, (float Times, float Plus, float Slope)> settings)
    {
        for (var channel = 0; channel < x.Channels; channel++)
        {
            var (times, plus, slope) = settings(channel);
            var (from, to) = (channel * x.Area, (channel + 1) * x.Area);
            for (; from <= to - Vector<float>.Count; from += Vector<float>.Count)
            {
                var value = new Vector<float>(x.Values, from) * times + new Vector<float>(plus);
                (Vector.Max(value, default) + Vector.Min(value, default) * slope).CopyTo(y.Values, from);
            }
            for (; from < to; from++)
            {
                var value = x.Values[from] * times + plus;
                y.Values[from] = value < 0 ? value * slope : value;
            }
        }
        return y;
    }

    private static Tensor Fill(Tensor y, Func<int, float> value)
    {
        for (var at = 0; at < y.Values.Length; at++) y.Values[at] = value(at);
        return y;
    }

    /// 네 칸 가운데 가장 큰 값만 남겨 반으로 줄인다.
    private static Tensor Halve(Tensor x, Tensor y)
    {
        for (var at = 0; at < y.Values.Length; at++)
        {
            var corner = at / y.Width * 2 * x.Width + at % y.Width * 2;
            float Value(int right, int down) => x.Values[corner + down * x.Width + right];
            y.Values[at] = MathF.Max(MathF.Max(Value(0, 0), Value(1, 0)), MathF.Max(Value(0, 1), Value(1, 1)));
        }
        return y;
    }

    /// 한 칸을 네 칸으로 늘린다.
    private static Tensor Double(Tensor x, Tensor y)
    {
        for (var at = 0; at < y.Values.Length; at++) y.Values[at] = x.Values[at / y.Width / 2 * x.Width + at % y.Width / 2];
        return y;
    }

    public static float Dot(ReadOnlySpan<float> a, ReadOnlySpan<float> b)
    {
        var (sum, at) = (Vector<float>.Zero, 0);
        for (; at <= a.Length - Vector<float>.Count; at += Vector<float>.Count) sum += new Vector<float>(a[at..]) * new Vector<float>(b[at..]);
        var total = Vector.Sum(sum);
        for (; at < a.Length; at++) total += a[at] * b[at];
        return total;
    }

    // MARK: 파일 읽기

    /// 모델(7번 칸) 안에 그래프가 있고, 그래프 안에 연산(1번 칸)과 무게(5번 칸)가 늘어서 있다.
    public Network(ReadOnlyMemory<byte> file)
    {
        foreach (var part in Fields(file).Where(it => it.Field == 7).SelectMany(it => Fields(it.Bytes)))
        {
            if (part.Field == 1) nodes.Add(ReadNode(part.Bytes));
            if (part.Field == 5) ReadWeight(part.Bytes);
        }
    }

    private static Node ReadNode(ReadOnlyMemory<byte> bytes)
    {
        var node = new Node();
        foreach (var part in Fields(bytes))
        {
            if (part.Field == 1) node.Inputs.Add(part.Text);
            if (part.Field == 2) node.Output = part.Text;
            if (part.Field == 4) node.Kind = part.Text;
            if (part.Field != 5) continue;
            // 이 모델들은 가로와 세로 설정이 같아서 첫 숫자만 있으면 된다.
            var setting = Fields(part.Bytes).ToLookup(it => it.Field);
            var name = setting[1].First().Text;
            foreach (var value in setting[3].Concat(setting[8]).Take(1)) node.Settings[name] = value.Number;
            foreach (var value in setting[2]) if (name == "epsilon") node.Epsilon = BinaryPrimitives.ReadSingleLittleEndian(value.Bytes.Span);
        }
        return node;
    }

    private void ReadWeight(ReadOnlyMemory<byte> bytes)
    {
        var parts = Fields(bytes).ToLookup(it => it.Field);
        foreach (var numbers in parts[4].Concat(parts[9]).Take(1)) weights[parts[8].First().Text] = MemoryMarshal.Cast<byte, float>(numbers.Bytes.Span).ToArray();
    }

    /// ONNX는 프로토콜 버퍼이다. 번호가 붙은 칸이 이어지고, 칸에는 숫자나 바이트 묶음이 들어 있다.
    private readonly record struct Part(int Field, long Number, ReadOnlyMemory<byte> Bytes)
    {
        public string Text => Encoding.UTF8.GetString(Bytes.Span);
    }

    private static IEnumerable<Part> Fields(ReadOnlyMemory<byte> data)
    {
        while (!data.IsEmpty)
        {
            var key = ReadNumber(ref data);
            var number = (key & 7) is 0 or 2 ? ReadNumber(ref data) : 0;
            var length = (key & 7) switch { 0 => 0, 1 => 8, 5 => 4, _ => (int)number };
            yield return new((int)(key >> 3), number, data[..length]);
            data = data[length..];
        }
    }

    private static long ReadNumber(ref ReadOnlyMemory<byte> data)
    {
        var (number, at) = (0L, 0);
        byte part;
        do
        {
            part = data.Span[at];
            number |= (part & 127L) << (7 * at++);
        } while (part > 127);
        data = data[at..];
        return number;
    }
}
