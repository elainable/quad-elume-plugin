# quad-elume

**quad-elume** is a [quad](https://github.com/elainable/quad-elume) provider for the [elume](https://github.com/elainable/elume) 2D engine: write UI the way you write it for Roblox (`q.Elem "Frame" { ... }`, `UDim2`, `Color3`, `UIListLayout`, `TextBox`, `q.Tween`), and quad-elume lays it out, draws it with `@elume/gfx` and feeds it mouse and keyboard input. The rest of this document is in Korean.

---

quad-elume은 [quad](https://github.com/elainable/quad-elume)를 [elume](https://github.com/elainable/elume) 엔진 위에서 쓰게 해 주는 provider입니다. Roblox에서 quad로 짜던 UI 코드를 거의 그대로 elume에서 돌리는 것이 목표입니다.

- 원소 트리는 Roblox Instance를 흉내 낸 Luau 테이블입니다. quad는 그 트리를 Roblox에서와 똑같이 만들고, 고치고, 지웁니다.
- 매 프레임 `QuadElumeDraw(window)` 한 번이 레이아웃, 그리기, 입력을 모두 처리합니다.
- `UDim2`, `Color3` 같은 값 타입은 전역이 아니라 `q.UDim2`처럼 모듈 값입니다.

## 목차

- [필요한 것](#필요한-것)
- [시작하기](#시작하기)
- [구조](#구조)
- [원소](#원소)
- [모디파이어 원소](#모디파이어-원소)
- [값 타입](#값-타입)
- [이벤트와 입력](#이벤트와-입력)
- [TextBox](#textbox)
- [Tween과 Animate](#tween과-animate)
- [Modifier와 Spread](#modifier와-spread)
- [Roblox와 다른 점](#roblox와-다른-점)
- [테스트](#테스트)

## 필요한 것

- **elume 0.1.8 이상.** 회전한 clip과 `gfx.gradient`가 0.1.8에서 들어왔습니다. TextBox의 한글 입력(IME), 키 반복, 클립보드는 0.1.7부터 있습니다.
- **quad-base 4.1.x.** `UseProvider`를 부를 때 버전을 검사하며, 맞지 않으면 에러를 냅니다.
- **pesde.** 의존성은 `quad_types`, `type_version_check`이고, 개발 의존성은 `quad_base`입니다.

> 지금은 quad 레포 안에서 `quad-elume/` submodule로 씁니다. `pesde.toml`이 의존성을 `workspace`로 가리키기 때문에, 이 레포만 따로 받아서는 설치되지 않습니다.

## 시작하기

```luau
const QuadElume = require("./quad_elume")
const Quad = require("./quad_base")
const time = require("@elume/time")

const q = Quad.NewModule():UseProvider(QuadElume.QuadElume)
const UDim2, Color3 = q.UDim2, q.Color3

const Frame = q.Elem "Frame"
const TextButton = q.Elem "TextButton"

const count = q.Source(0)

const root = q.Elem "Window" {
    BackgroundColor3 = Color3.fromRGB(20, 20, 26),

    Frame {
        AnchorPoint = q.Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(240, 120),
        BackgroundColor3 = Color3.fromRGB(35, 35, 42),
        UICorner = 12,

        TextButton {
            Size = UDim2.new(1, -24, 0, 48),
            Position = UDim2.fromOffset(12, 36),
            Text = count:Compute(function(c)
                return `눌린 횟수: {c:Get()}`
            end),
            Activated = function()
                count:Set(count:Get() + 1)
            end,
        },
    },
}

while true do
    QuadElume.QuadElumeDraw(root)
    time.frame()
end
```

- 맨 위 원소는 반드시 `Window`여야 합니다. 그 밖의 원소를 넘기면 `QuadElumeDraw`가 에러를 냅니다. `Window`는 창 전체를 덮고, `BackgroundColor3`가 창의 배경색이 됩니다.
- `QuadElumeDraw`는 그리기만 하고 기다리지 않습니다. 다음 프레임을 기다리는 일은 `time.frame()`이 합니다.
- 더 큰 예시는 [`preview.luau`](./preview.luau)에 있습니다. 컴포넌트, `q.Modifier`, `q.Spread`, `q.Slot():List`, `q.Store`, `q.Animate`를 한 화면에 모았습니다. quad 레포 루트에서 `pesde install`을 한 다음 `elume run quad-elume`으로 띄웁니다(`.config.luau`의 `main`이 `preview.luau`입니다).

## 구조

한 프레임은 다음 순서로 돕니다.

1. **TweenPlayer**: 움직이는 중인 Tween의 프로퍼티를 이번 프레임의 값으로 갱신합니다.
2. **PipelineLayout**: 트리를 내려가며 `Size`, `Position`, `AnchorPoint`와 모디파이어(`UIPadding`, `UIListLayout`, 제약 등)로 각 원소의 자리를 정합니다. 결과는 그릴 순서대로 늘어선 평평한 목록 하나입니다. 이때 `AbsolutePosition`, `AbsoluteSize`가 채워집니다.
3. **PipelineRender**: 그 목록을 차례로 `@elume/gfx`로 그립니다. 사각형, 모서리, 테두리, 그라데이션, 글자, 이미지, 스크롤바가 여기서 그려집니다.
4. **PipelineInput**: 같은 목록을 위에서부터 훑어 마우스 아래의 원소를 찾고 이벤트를 보냅니다. 휠 스크롤, 스크롤바 끌기, TextBox 입력도 여기서 처리합니다.

그리기와 클릭 판정이 같은 목록을 쓰기 때문에, 화면에 보이는 자리와 눌리는 자리가 항상 같습니다. 회전, `ClipsDescendants`, `ZIndex`도 두 단계에 똑같이 적용됩니다.

| 파일 | 하는 일 |
|---|---|
| `src/init.luau` | `QuadElume`(provider), `QuadElumeDraw` |
| `src/Factory*.luau` | quad가 provider에게 요구하는 것: 원소 생성, 핸들러, 네이티브 연산, 수명, 타이머, Tween, Modifier/Spread |
| `src/Instance*.luau` | Instance 테이블, 클래스별 기본값과 props 타입, 이벤트 목록 |
| `src/Pipeline*.luau` | 레이아웃, 그리기, 클립, 글자 배치, TextBox, 입력 |
| `src/Tween*.luau` | Tween 값, easing, 프레임마다 값을 움직이는 진행기 |
| `src/UDim.luau` 등 | 값 타입 |

## 원소

### 공통 (GuiObject)

`Frame`, `TextLabel`, `TextButton`, `TextBox`, `ImageLabel`, `ImageButton`, `ScrollingFrame`이 공통으로 받는 프로퍼티입니다.

| 프로퍼티 | 기본값 | 설명 |
|---|---|---|
| `Name` | 클래스 이름 | |
| `Size` | `UDim2.fromOffset(100, 100)` | 부모 크기에 대한 Scale과 픽셀 Offset |
| `Position` | `UDim2.new()` | |
| `AnchorPoint` | `Vector2.zero` | |
| `Rotation` | `0` | 도 단위입니다. 원소의 가운데를 축으로 돌고, 자식도 같이 돕니다. 클릭 판정도 같이 돕니다. |
| `BackgroundColor3` | `(163, 162, 165)` | |
| `BackgroundTransparency` | `0` | |
| `Visible` | `true` | `false`면 자식까지 그리지 않고 클릭도 받지 않습니다. |
| `ZIndex` | `1` | 형제 사이의 그리는 순서입니다. 같으면 먼저 놓인 것이 아래에 깔립니다. |
| `LayoutOrder` | `0` | `UIListLayout`과 `UIGridLayout`이 이 순서로 놓습니다. |
| `ClipsDescendants` | `false` | 자식을 이 원소의 사각형 밖으로 나가지 않게 자릅니다. 회전한 원소에서도 자릅니다. |
| `Active` | `false` | `true`면 아래에 깔린 원소에 클릭이 닿지 않게 막습니다. 버튼, TextBox, ScrollingFrame은 기본이 `true`입니다. |
| `UICorner` | `0` | 모서리 반지름(픽셀)입니다. Roblox의 `UICorner` 원소 대신 숫자 하나를 프로퍼티로 받습니다. |
| `AbsolutePosition`, `AbsoluteSize` | | 읽기 전용입니다. 레이아웃이 매 프레임 채웁니다. |

### Window, ScreenGui

- `Window`는 맨 위 원소입니다. `BackgroundColor3`가 창의 배경색입니다.
- `ScreenGui`는 `Enabled = false`이면 그 아래를 통째로 그리지 않습니다.

### TextLabel, TextButton

| 프로퍼티 | 기본값 | 설명 |
|---|---|---|
| `Text` | `"Label"` / `"Button"` | |
| `TextColor3`, `TextTransparency` | 검정, `0` | |
| `TextSize` | `14` | 픽셀 단위입니다. |
| `TextScaled` | `false` | 상자에 맞게 글자 크기를 키우거나 줄입니다. |
| `TextWrapped` | `false` | 상자 너비에서 줄을 바꿉니다. |
| `TextXAlignment` | `"Center"` | `"Left"`, `"Center"`, `"Right"` |
| `TextYAlignment` | `"Center"` | `"Top"`, `"Center"`, `"Bottom"` |
| `Font` | `""` | 폰트 파일 경로입니다. 비워 두면 OS 기본 폰트를 씁니다. 같은 경로는 한 번만 읽습니다. |

`UIPadding`이 있으면 글자는 패딩을 뺀 안쪽 상자에 놓입니다.

### ImageLabel, ImageButton

| 프로퍼티 | 기본값 | 설명 |
|---|---|---|
| `Image` | `""` | 이미지 파일 경로 |
| `ImageColor3`, `ImageTransparency` | 흰색, `0` | |
| `ScaleType` | `"Stretch"` | `"Stretch"`, `"Fit"`(비율 유지, 안에 맞춤), `"Crop"`(비율 유지, 꽉 채우고 넘치는 쪽을 자름) |

### ScrollingFrame

| 프로퍼티 | 기본값 | 설명 |
|---|---|---|
| `CanvasSize` | `UDim2.fromScale(0, 2)` | 안쪽 내용의 크기 |
| `CanvasPosition` | `Vector2.zero` | 스크롤 위치입니다. 휠과 스크롤바가 바꾸고, 직접 넣어도 됩니다. |
| `ScrollingEnabled` | `true` | |
| `ScrollBarThickness` | `12` | |
| `ScrollBarImageColor3`, `ScrollBarImageTransparency` | 흰색, `0` | |
| `AbsoluteCanvasSize`, `AbsoluteWindowSize` | | 읽기 전용 |

- 마우스 휠은 세로로 스크롤합니다. 마우스 아래에서 가장 안쪽에 있고 더 움직일 수 있는 ScrollingFrame이 움직입니다.
- `CanvasSize`가 창보다 넓으면 가로 스크롤바도 생깁니다. 가로는 스크롤바나 `CanvasPosition`으로 움직입니다.
- 스크롤바를 잡고 끌 수 있습니다. 바 위나 아래의 빈 레일을 누르면 한 화면씩 넘어갑니다.
- 기본으로 `ClipsDescendants = true`입니다.

## 모디파이어 원소

Roblox처럼 원소의 자식으로 놓으면 부모에 적용됩니다.

| 원소 | 프로퍼티 | 설명 |
|---|---|---|
| `UIPadding` | `PaddingTop`, `PaddingBottom`, `PaddingLeft`, `PaddingRight` (`UDim`) | 자식과 글자가 놓이는 안쪽 상자를 줄입니다. |
| `UIListLayout` | `FillDirection`, `Padding`, `HorizontalAlignment`, `VerticalAlignment` | 자식을 `LayoutOrder` 순서로 한 줄에 늘어놓습니다. |
| `UIGridLayout` | `CellSize`, `CellPadding`, `FillDirection`, `FillDirectionMaxCells`, `HorizontalAlignment`, `VerticalAlignment` | 자식을 같은 크기의 칸에 놓고, 줄이 차면 다음 줄로 넘어갑니다. |
| `UIStroke` | `Color`, `Thickness`, `Transparency`, `Enabled`, `ApplyStrokeMode` | 테두리입니다. 글자가 있는 원소에서 `"Contextual"`(기본)은 글자에 외곽선을, `"Border"`는 상자에 테두리를 그립니다. 모서리 반지름을 따라갑니다. |
| `UIGradient` | `Color` (`ColorSequence`), `Transparency` (`NumberSequence`), `Rotation`, `Offset`, `Enabled` | 배경색에 곱해지는 그라데이션입니다. |
| `UIAspectRatioConstraint` | `AspectRatio`, `AspectType`, `DominantAxis` | 크기의 가로세로 비율을 고정합니다. `"FitWithinMaxSize"`와 `"ScaleWithParentSize"`를 지원합니다. |
| `UISizeConstraint` | `MinSize`, `MaxSize` (`Vector2`) | 크기를 범위 안으로 묶습니다. 비율 제약 다음에 적용됩니다. |

`UIGradient`는 엔진이 두 색 사이만 섞을 수 있어서 처음과 마지막 keypoint만 씁니다. 배경에만 걸리고 글자와 이미지에는 걸리지 않습니다.

## 값 타입

모두 `q.` 아래에 있습니다. 얼린 값이라 바꿀 수 없고, 같은 값이면 `==`가 참입니다.

| 타입 | 만드는 법 |
|---|---|
| `UDim` | `UDim.new(scale, offset)` |
| `UDim2` | `UDim2.new(xs, xo, ys, yo)`, `UDim2.fromScale(x, y)`, `UDim2.fromOffset(x, y)` |
| `Vector2` | `Vector2.new(x, y)`, `Vector2.zero`, `Vector2.one` |
| `Color3` | `Color3.new(r, g, b)` (0~1), `Color3.fromRGB(r, g, b)` (0~255) |
| `ColorSequence` | `ColorSequence.new(color)`, `ColorSequence.new(from, to)`, `ColorSequence.new({ ColorSequenceKeypoint.new(time, color), ... })` |
| `NumberSequence` | `NumberSequence.new(n)`, `NumberSequence.new(from, to)`, `NumberSequence.new({ NumberSequenceKeypoint.new(time, value), ... })` |

`UDim`, `UDim2`, `Vector2`, `Color3`에는 `a:Lerp(b, alpha)`가 있습니다. Tween은 이 메서드로 값을 움직입니다.

## 이벤트와 입력

이벤트는 Roblox처럼 문자 키에 함수로 적습니다.

```luau
TextButton {
    Activated = function()
        print("눌림")
    end,
    MouseEnter = function()
        print("올라옴")
    end,
}
```

| 원소 | 이벤트 |
|---|---|
| 모든 GuiObject | `MouseEnter`, `MouseLeave`, `MouseMoved`, `MouseWheelForward`, `MouseWheelBackward` |
| `TextButton`, `ImageButton` | `Activated`, `MouseButton1Click`, `MouseButton1Down`, `MouseButton1Up`, `MouseButton2Click`, `MouseButton2Down`, `MouseButton2Up` |
| `TextBox` | `Focused`, `FocusLost(enterPressed)`, `TextChanged(text)` |

- 클릭은 마우스 아래에서 가장 위에 있는 원소가 받습니다. 그 위에 `Active`인 원소가 덮고 있으면 받지 못합니다.
- `MouseButton1Click`, `MouseButton2Click`, `Activated`는 버튼을 누른 원소와 뗀 원소가 같을 때만 불립니다. `Activated`는 왼쪽 버튼에만 불립니다.
- 원소가 지워진 뒤에는 이벤트가 불리지 않습니다.

## TextBox

| 프로퍼티 | 기본값 | 설명 |
|---|---|---|
| `Text` | `""` | 입력하면 바뀌고 `TextChanged`가 불립니다. |
| `PlaceholderText`, `PlaceholderColor3` | `""`, `(178, 178, 178)` | 비어 있을 때 보이는 글자 |
| `ClearTextOnFocus` | `true` | 포커스를 받을 때 내용을 비웁니다. |
| `MultiLine` | `false` | Enter가 줄바꿈이 됩니다. `false`면 Enter가 포커스를 놓습니다. |
| `TextEditable` | `true` | `false`면 선택과 복사만 됩니다. |
| `CursorPosition`, `SelectionStart` | `-1` | 바이트 위치입니다. 포커스가 없으면 `-1`입니다. |

할 수 있는 것은 다음과 같습니다.

- 클릭으로 커서 놓기, 끌어서 선택, 더블클릭으로 낱말 선택, 트리플클릭으로 전체 선택
- 방향키, Home/End(Ctrl과 같이 누르면 맨 앞/맨 끝), Ctrl + 좌우로 낱말 단위 이동
- Shift와 같이 누르면 선택이 넓어집니다. Shift + 클릭도 됩니다.
- Backspace/Delete(Ctrl과 같이 누르면 낱말 단위), 키를 누르고 있으면 반복
- Ctrl + A / C / X / V. 클립보드는 `@elume/clipboard`를 씁니다.
- 한글 같은 조합형 입력(IME). 조합 중인 글자에는 밑줄이 그어지고, 입력기 후보 창이 커서 옆에 뜹니다.
- 한 줄 상자는 커서를 따라 글자가 옆으로 밀립니다. `MultiLine`은 `TextWrapped`와 같이 쓸 수 있습니다.
- Esc나 상자 밖을 누르면 포커스를 놓습니다.

`q.Out`과 `q.OnChange`는 아직 없습니다. 입력한 값은 `TextChanged`로 받아 Source에 넣습니다.

```luau
const name = q.Source("")

TextBox {
    Text = name,
    TextChanged = function(text: string)
        name:Set(text)
    end,
}
```

## Tween과 Animate

quad-roblox의 `q.Tween`, `q.Animate`와 쓰는 법이 같습니다. 프로퍼티 자리에 일반 값 대신 Tween을 넣으면 그 값까지 움직입니다.

```luau
const open = q.Source(false)

Frame {
    Size = open:Compute(function(o)
        return q.Tween {
            Value = if o:Get() then UDim2.fromOffset(300, 200) else UDim2.fromOffset(100, 40),
            Time = 0.3,
            Style = "Back",
            Direction = "Out",
        }
    end),
}
```

값이 바뀔 때마다 같은 옵션으로 움직이게 하려면 `:Apply(q.Animate { ... })`를 붙입니다.

```luau
TextLabel {
    TextColor3 = count:Compute(function(c)
        return if c:Get() >= 10 then Color3.fromRGB(255, 190, 0) else Color3.new(1, 1, 1)
    end):Apply(q.Animate { Time = 0.2 }),
}
```

| 옵션 | 기본값 | 설명 |
|---|---|---|
| `Value` | (필수) | 움직여 갈 값 |
| `Time` | `1` | 초 |
| `Style` | `"Quad"` | `"Linear"`, `"Sine"`, `"Quad"`, `"Cubic"`, `"Quart"`, `"Quint"`, `"Exponential"`, `"Circular"`, `"Back"`, `"Elastic"`, `"Bounce"` |
| `Direction` | `"Out"` | `"In"`, `"Out"`, `"InOut"` |
| `DelayTime` | `0` | 시작 전에, 그리고 반복할 때마다 기다리는 시간 |
| `RepeatCount` | `0` | 더 반복할 횟수입니다. `-1`이면 끝없이 반복합니다. |
| `Reverses` | `false` | 갔다가 돌아옵니다. 끝나면 출발한 값에 있습니다. |
| `Override` | `"Cancel"` | 움직이는 중에 새 Tween이 오면 `"Cancel"`은 지금 위치에서, `"Finish"`는 앞 목표 값에서 새로 출발합니다. |
| `Dedup` | `true` | 목표가 같은 Tween이 다시 오면 무시합니다. `false`면 매번 처음부터 다시 움직입니다. |
| `Started`, `Completed`, `Cancelled` | | `(inst, prop, value)`로 불리는 콜백 |
| `CanAnimate` | `true` | `Animate`만 받습니다. `false`면 움직이지 않고 바로 값을 넣습니다. 콜백은 그래도 불립니다. |

- 프로퍼티에 처음 들어가는 값은 Tween이라도 움직이지 않고 바로 들어갑니다. 원소가 처음 뜰 때 기본값에서부터 날아오지 않게 하기 위해서입니다.
- 움직이는 값은 `number`, `UDim`, `UDim2`, `Vector2`, `Color3`입니다. 그 밖의 값은 시간이 다 됐을 때 한 번에 바뀝니다.
- Tween이 움직이는 중에 일반 값을 넣으면 Tween은 멈추고(`Cancelled`) 그 값이 들어갑니다.
- 시간은 `time.elapsed()`로 재고, 값은 `QuadElumeDraw`를 부를 때마다 갱신됩니다.
- `q.isTween(v)`, `tween:Mapped(fn)`도 있습니다.

## Modifier와 Spread

`q.Modifier "Class" { ... }`는 프로퍼티 묶음이고, `q.Spread "Class" { ... }`는 이벤트와 자식까지 담는 원소 테이블 조각입니다. 둘 다 원소의 숫자 키 자리에 놓습니다.

```luau
const Card = q.Modifier "Frame" {
    BackgroundColor3 = Color3.fromRGB(35, 35, 42),
    UICorner = 12,
}

const function Field(props: { Box: any })
    return q.Elem "TextBox" {
        Size = UDim2.new(1, 0, 0, 36),
        q.Elem "UIStroke" { ApplyStrokeMode = "Border" },
        props.Box,
    }
end

Field {
    Box = q.Spread "TextBox" {
        PlaceholderText = "이름",
        FocusLost = function(enterPressed: boolean)
            print("입력 끝", enterPressed)
        end,
    },
}
```

- 원소 하나는 한 자리에만 붙을 수 있습니다. 그래서 여러 곳에 쓰는 Spread에는 `UIStroke { ... }` 같은 원소를 넣지 말고, 원소가 붙는 것은 위의 `Field`처럼 컴포넌트로 만듭니다.
- 클래스 계층을 등록하지 않아서 `mod:AsTextButton()` 같은 하위 클래스 변환은 아직 되지 않습니다.

## Roblox와 다른 점

- **값 타입이 전역이 아닙니다.** `q.UDim2`, `q.Color3`처럼 모듈에서 꺼내 씁니다.
- **Enum 대신 문자열을 씁니다.** `FillDirection = "Horizontal"`, `TextXAlignment = "Left"`, `Style = "Back"`처럼 씁니다.
- **`UICorner`는 프로퍼티입니다.** 원소 대신 `UICorner = 8`처럼 숫자를 받습니다.
- **맨 위는 `Window`입니다.** `ScreenGui`는 `Window` 아래에 둡니다.
- **`TweenInfo`가 없습니다.** `Info = TweenInfo.new(...)` 대신 옵션을 하나씩 넘깁니다.
- **`q.Out`, `q.OnChange`가 없습니다.** 엔진이 바꾸는 값은 `TextChanged` 같은 이벤트로 받습니다.
- **회전한 clip이 겹치면 안쪽 것만 남습니다.** 같은 회전 아래에서 겹친 clip은 교집합으로 자르지만, 다른 각도로 돌아간 clip 안에 clip이 또 있으면 안쪽 하나만 적용됩니다. 서로 다른 각도의 두 사각형은 교집합을 사각형 하나로 나타낼 수 없기 때문입니다.
- **Compute에서 빠진 원소는 부모만 떨어집니다.** 지워지지 않기 때문에, 그 원소의 Tween은 Roblox에서처럼 끝까지 돕니다. 지워진 원소의 Tween은 콜백 없이 멈춥니다.

## 테스트

테스트는 진짜 창을 띄우지 않습니다. [`test/fake.luau`](./test/fake.luau)가 `@elume/*` 모듈을 가짜로 채우고 gfx 호출을 한 줄씩 기록하며, spec은 그 기록과 프로퍼티 값을 확인합니다. 마우스, 키보드, IME, 클립보드, 시간도 가짜로 흉내 냅니다.

quad 레포 루트에서 이렇게 돌립니다.

```sh
for f in quad-elume/test/spec*.luau; do luau "$f"; done
cd quad-elume && luau-analyze src/*.luau preview.luau test/*.luau
```

| spec | 보는 것 |
|---|---|
| `spec.provider` | `UseProvider`, 버전 검사 |
| `spec.backend` | 네이티브 연산, 수명, 타이머 |
| `spec.elem` | 원소 생성, 프로퍼티, 이벤트, 자식, Modifier/Spread |
| `spec.units` | 값 타입 |
| `spec.render` | 레이아웃과 그리기 전부 |
| `spec.pointer` | 클릭 판정, 이벤트, 스크롤, 스크롤바 |
| `spec.textbox` | TextBox 입력, 선택, 클립보드, IME |
| `spec.tween` | Tween, Animate, 콜백 |
| `spec.leak` | Destroy한 원소가 GC로 회수되는지 |

## 라이선스

MIT
