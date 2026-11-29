using UnityEngine;
using UnityEngine.Rendering;

public static class GameBootstrap
{
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    private static void BuildPrototype()
    {
        if (GameObject.Find("BlockWorld_Runtime") != null) return;

        var root = new GameObject("BlockWorld_Runtime");
        CreateLighting();
        CreateWorld(root.transform);
        CreatePlayer(root.transform);
    }

    private static void CreateLighting()
    {
        RenderSettings.ambientMode = AmbientMode.Flat;
        RenderSettings.ambientLight = new Color(0.48f, 0.52f, 0.58f);
        RenderSettings.fog = true;
        RenderSettings.fogColor = new Color(0.62f, 0.72f, 0.78f);
        RenderSettings.fogMode = FogMode.Linear;
        RenderSettings.fogStartDistance = 28f;
        RenderSettings.fogEndDistance = 72f;

        var sun = new GameObject("Sun Light").AddComponent<Light>();
        sun.type = LightType.Directional;
        sun.intensity = 1.15f;
        sun.color = new Color(1f, 0.93f, 0.78f);
        sun.transform.rotation = Quaternion.Euler(48f, -32f, 0f);
        sun.shadows = LightShadows.Soft;
    }

    private static void CreateWorld(Transform parent)
    {
        var grass = MakeMaterial(new Color(0.24f, 0.48f, 0.22f));
        var dirt = MakeMaterial(new Color(0.34f, 0.24f, 0.16f));
        var stone = MakeMaterial(new Color(0.42f, 0.44f, 0.46f));
        var bark = MakeMaterial(new Color(0.28f, 0.17f, 0.10f));
        var leaves = MakeMaterial(new Color(0.16f, 0.38f, 0.18f));

        for (int x = -12; x < 12; x++)
        for (int z = -12; z < 12; z++)
        {
            CreateCube("Grass", new Vector3(x, -0.5f, z), Vector3.one, grass, parent);
            if ((x * 7 + z * 11) % 19 == 0)
                CreateCube("Stone patch", new Vector3(x, 0.02f, z), new Vector3(0.45f, 0.12f, 0.45f), stone, parent);
        }

        for (int i = 0; i < 9; i++)
        {
            float x = Mathf.Sin(i * 2.4f) * 8f;
            float z = Mathf.Cos(i * 1.7f) * 8f;
            CreateCube("Tree trunk", new Vector3(x, 1.2f, z), new Vector3(0.65f, 2.4f, 0.65f), bark, parent);
            CreateCube("Tree crown", new Vector3(x, 3.0f, z), new Vector3(2.8f, 2.2f, 2.8f), leaves, parent);
        }

        for (int i = 0; i < 12; i++)
        {
            float x = Mathf.Cos(i * 1.9f) * 6f;
            float z = Mathf.Sin(i * 2.1f) * 6f;
            CreateCube("Boulder", new Vector3(x, 0.25f, z), new Vector3(0.8f + (i % 3) * 0.25f, 0.55f, 0.75f), stone, parent);
        }
    }

    private static void CreatePlayer(Transform parent)
    {
        var player = new GameObject("Player");
        player.transform.position = new Vector3(0f, 1.2f, -3f);
        player.transform.SetParent(parent);
        var controller = player.AddComponent<CharacterController>();
        controller.height = 1.8f;
        controller.radius = 0.32f;
        controller.center = new Vector3(0f, 0.9f, 0f);
        var cameraObject = new GameObject("Player Camera");
        cameraObject.transform.SetParent(player.transform);
        cameraObject.transform.localPosition = new Vector3(0f, 1.55f, 0f);
        cameraObject.tag = "MainCamera";
        cameraObject.AddComponent<Camera>();
        cameraObject.AddComponent<AudioListener>();

        // Add the controller only after its child camera exists, because Awake
        // immediately looks up that camera.
        player.AddComponent<MobilePlayerController>();
    }

    private static Material MakeMaterial(Color color)
    {
        var shader = Shader.Find("Standard");
        var material = new Material(shader);
        material.color = color;
        return material;
    }

    private static void CreateCube(string objectName, Vector3 position, Vector3 scale, Material material, Transform parent)
    {
        var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
        cube.name = objectName;
        cube.transform.SetParent(parent);
        cube.transform.position = position;
        cube.transform.localScale = scale;
        cube.GetComponent<Renderer>().sharedMaterial = material;
    }

}
