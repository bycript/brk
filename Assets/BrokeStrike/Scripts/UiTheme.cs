using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace BrokeStrike
{
    /// <summary>Tema visual global estilo Rockstar Games + fábrica de widgets uGUI.</summary>
    public static class UiTheme
    {
        static Font _font;
        public static Font Font()
        {
            if (_font == null) _font = Resources.GetBuiltinResource<Font>("Arial.ttf");
            return _font;
        }

        public static Canvas MakeCanvas(Transform parent, string name, int sort = 10)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var canvas = go.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = sort;
            var scaler = go.AddComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920, 1080);
            scaler.matchWidthOrHeight = 0.5f;
            go.AddComponent<GraphicRaycaster>();
            return canvas;
        }

        public static void EnsureEventSystem()
        {
            if (Object.FindObjectOfType<EventSystem>() != null) return;
            var go = new GameObject("EventSystem");
            go.AddComponent<EventSystem>();
            go.AddComponent<StandaloneInputModule>();
            Object.DontDestroyOnLoad(go);
        }

        public static void SetRect(RectTransform rt, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax)
        {
            rt.anchorMin = aMin; rt.anchorMax = aMax;
            rt.offsetMin = offMin; rt.offsetMax = offMax;
        }

        public static RectTransform Panel(Transform parent, string name, Color color, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax, bool border = false)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var rt = go.AddComponent<RectTransform>();
            SetRect(rt, aMin, aMax, offMin, offMax);
            var img = go.AddComponent<UnityEngine.UI.Image>();
            img.color = color;
            if (border)
            {
                var outline = go.AddComponent<Outline>();
                outline.effectColor = GameConfig.C_BORDER;
                outline.effectDistance = new Vector2(2f, -2f);
            }
            return rt;
        }

        public static Text Text(Transform parent, string name, string content, int size, Color color, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax, TextAnchor align = TextAnchor.MiddleLeft)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var rt = go.AddComponent<RectTransform>();
            SetRect(rt, aMin, aMax, offMin, offMax);
            var t = go.AddComponent<UnityEngine.UI.Text>();
            t.font = Font();
            t.text = content;
            t.fontSize = size;
            t.color = color;
            t.alignment = align;
            t.horizontalOverflow = HorizontalWrapMode.Overflow;
            t.verticalOverflow = VerticalWrapMode.Overflow;
            t.supportRichText = true;
            return t;
        }

        public static Button Button(Transform parent, string name, string label, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax, int fontSize = 22, System.Action onClick = null)
        {
            var rt = Panel(parent, name, GameConfig.C_CARD, aMin, aMax, offMin, offMax, true);
            var btn = rt.gameObject.AddComponent<UnityEngine.UI.Button>();
            var colors = btn.colors;
            colors.normalColor = new Color(1f, 1f, 1f, 1f);
            colors.highlightedColor = new Color(1.25f, 1.2f, 1f, 1f);
            colors.pressedColor = new Color(0.8f, 0.8f, 0.75f, 1f);
            colors.fadeDuration = 0.08f;
            btn.colors = colors;
            var img = rt.GetComponent<Image>();
            img.color = GameConfig.C_CARD;
            var txt = Text(rt, "label", label, fontSize, GameConfig.C_TEXT, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
            txt.alignment = TextAnchor.MiddleCenter;
            if (onClick != null) btn.onClick.AddListener(() => { AudioManager.Play2d("ui_click", 0.5f, 0f); onClick(); });
            return btn;
        }

        public static Slider Slider(Transform parent, string name, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax, float value, System.Action<float> onChange = null)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var rt = go.AddComponent<RectTransform>();
            SetRect(rt, aMin, aMax, offMin, offMax);
            // fondo
            var bg = Panel(rt, "bg", GameConfig.C_BORDER, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero);
            SetRect(bg, new Vector2(0f, 0.35f), new Vector2(1f, 0.65f), Vector2.zero, Vector2.zero);
            // fill
            var fillArea = new GameObject("fillArea").AddComponent<RectTransform>();
            fillArea.SetParent(rt, false);
            SetRect(fillArea, Vector2.zero, Vector2.one, new Vector2(6f, 0f), new Vector2(-6f, 0f));
            var fillGo = new GameObject("fill");
            fillGo.transform.SetParent(fillArea, false);
            var fillRt = fillGo.AddComponent<RectTransform>();
            var fillImg = fillGo.AddComponent<Image>();
            fillImg.color = GameConfig.C_AMBER;
            // handle
            var handleArea = new GameObject("handleArea").AddComponent<RectTransform>();
            handleArea.SetParent(rt, false);
            SetRect(handleArea, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero);
            var handleGo = new GameObject("handle");
            handleGo.transform.SetParent(handleArea, false);
            var handleRt = handleGo.AddComponent<RectTransform>();
            var handleImg = handleGo.AddComponent<Image>();
            handleImg.color = GameConfig.C_TEXT;
            handleRt.sizeDelta = new Vector2(10f, 26f);
            var slider = go.AddComponent<UnityEngine.UI.Slider>();
            slider.fillRect = fillRt;
            slider.handleRect = handleRt;
            slider.targetGraphic = handleImg;
            slider.direction = UnityEngine.UI.Slider.Direction.LeftToRight;
            slider.minValue = 0f; slider.maxValue = 1f;
            slider.value = value;
            if (onChange != null) slider.onValueChanged.AddListener(v => onChange(v));
            return slider;
        }

        public static GameObject ProgressBar(Transform parent, string name)
        {
            var root = Panel(parent, name, new Color(0f, 0f, 0f, 0.55f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-220f, 18f), new Vector2(220f, 30f), true);
            root.gameObject.SetActive(false);
            var fill = Panel(root, "fill", GameConfig.C_AMBER, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero);
            SetRect(fill, new Vector2(0f, 0.15f), new Vector2(0f, 0.85f), Vector2.zero, Vector2.zero);
            return root.gameObject;
        }

        public static void SetProgress(GameObject bar, float v)
        {
            if (bar == null) return;
            var fill = bar.transform.Find("fill") as RectTransform;
            if (fill != null)
            {
                SetRect(fill, new Vector2(0f, 0.15f), new Vector2(Mathf.Clamp01(v), 0.85f), Vector2.zero, Vector2.zero);
            }
        }

        public static Image ImageEl(Transform parent, string name, Texture2D tex, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax)
        {
            var rt = Panel(parent, name, Color.white, aMin, aMax, offMin, offMax);
            var img = rt.GetComponent<Image>();
            var sprite = Sprite.Create(tex, new Rect(0, 0, tex.width, tex.height), new Vector2(0.5f, 0.5f), 100f, 0, SpriteMeshType.FullRect, Vector4.zero, false);
            img.sprite = sprite;
            img.preserveAspect = true;
            return img;
        }
    }

    /// <summary>Visor 3D en vivo (menú/locker/deploy): personaje real riggeado girando sobre RenderTexture.</summary>
    public class LiveViewport
    {
        public RenderTexture texture;
        Camera _cam;
        Transform _pivot;
        GameObject _model;
        GameObject _showcase;
        float _angle;
        public bool autoSpin = true;

        public void Build(Transform parent)
        {
            if (_cam != null) return;
            texture = new RenderTexture(640, 480, 16);
            var root = new GameObject("LiveViewport");
            root.transform.SetParent(parent, false);
            _pivot = root.transform;
            _pivot.localPosition = new Vector3(0f, 1.0f, 0f);

            var modelHolder = new GameObject("model");
            modelHolder.transform.SetParent(_pivot, false);
            _pivot = modelHolder.transform;

            _cam = new GameObject("vpCam").AddComponent<Camera>();
            _cam.transform.SetParent(root.transform, false);
            _cam.transform.localPosition = new Vector3(0f, 1.15f, 2.9f);
            _cam.transform.localRotation = Quaternion.Euler(6f, 180f, 0f);
            _cam.targetTexture = texture;
            _cam.backgroundColor = GameConfig.C_BG0;
            _cam.clearFlags = CameraClearFlags.SolidColor;
            _cam.cullingMask = ~0;
            _cam.fieldOfView = 38f;

            var lightGo = new GameObject("vpLight");
            lightGo.transform.SetParent(root.transform, false);
            lightGo.transform.localPosition = new Vector3(1.5f, 3f, 2f);
            lightGo.transform.localRotation = Quaternion.Euler(45f, 215f, 0f);
            var li = lightGo.AddComponent<Light>();
            li.type = LightType.Directional;
            li.intensity = 1.1f;
            li.shadows = LightShadows.None;
            li.cullingMask = ~(1 << LayerMask.NameToLayer("Player"));

            SetOperator(SettingsManager.Cur.opId);
        }

        public void SetOperator(string opId)
        {
            if (_model != null) Object.Destroy(_model);
            var proto = MapBuilder.LoadModel("Soldier", 1.78f);
            if (proto == null) return;
            _model = Object.Instantiate(proto);
            _model.transform.SetParent(_pivot, false);
            _model.transform.localPosition = Vector3.zero;
            _model.transform.localRotation = Quaternion.Euler(0f, 0f, 0f);
            _model.SetActive(true);
            var op = GameConfig.OpById(opId);
            foreach (var r in _model.GetComponentsInChildren<MeshRenderer>())
            {
                r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                var mats = r.sharedMaterials;
                var copies = new Material[mats.Length];
                for (int i = 0; i < mats.Length; i++)
                {
                    var m = new Material(mats[i]);
                    if (m.HasProperty("_Color")) m.color = m.color * op.bodyTint;
                    copies[i] = m;
                }
                r.materials = copies;
            }
            // arma en mano para el visor
            var rifle = MapBuilder.LoadModel("Rifle_AK47", 0.85f);
            if (rifle != null)
            {
                var w = Object.Instantiate(rifle);
                w.transform.SetParent(_model.transform, false);
                w.transform.localPosition = new Vector3(0.16f, 1.05f, 0.25f);
                w.transform.localRotation = Quaternion.Euler(0f, 0f, 0f);
                w.SetActive(true);
            }
            if (_showcase != null) { Object.Destroy(_showcase); _showcase = null; }
        }

        public void SetShowcase(string modelName)
        {
            if (string.IsNullOrEmpty(modelName)) { SetOperator(SettingsManager.Cur.opId); return; }
            if (_showcase != null) Object.Destroy(_showcase);
            if (_model != null) _model.SetActive(false);
            var proto = MapBuilder.LoadModel(modelName, 1.78f);
            if (proto == null) return;
            _showcase = Object.Instantiate(proto);
            _showcase.transform.SetParent(_pivot, false);
            _showcase.SetActive(true);
            foreach (var r in _showcase.GetComponentsInChildren<MeshRenderer>())
                r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
        }

        public void Update()
        {
            if (autoSpin && _pivot != null)
            {
                _angle += Time.deltaTime * 26f;
                if (Input.GetKey(KeyCode.Mouse0)) _angle += Input.GetAxis("Mouse X") * 4f;
                _pivot.localRotation = Quaternion.Euler(0f, _angle, 0f);
            }
        }

        public void Dispose()
        {
            if (_cam != null) Object.Destroy(_cam.gameObject);
            if (texture != null) texture.Release();
            _cam = null;
        }
    }
}
