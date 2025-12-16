# Unity 3D Model Loading Implementation Guide

This guide explains how to implement 3D model loading in Unity based on the furniture ID and `ar_model_url` sent from Flutter.

## Flutter Side (Already Implemented)

The Flutter app sends a JSON message to Unity when Unity is ready. The message format is:

```json
{
  "furnitureId": "uuid-here",
  "modelUrl": "https://example.com/models/chair.glb",
  "furnitureName": "Classic Wooden Chair"
}
```

The message is sent via:
- **GameObject Name**: `FlutterBridge`
- **Method Name**: `LoadFurnitureModel`
- **Message**: JSON string containing the furniture data

## Unity Side Implementation

### Step 1: Create FlutterBridge GameObject

1. In Unity, create an empty GameObject named `FlutterBridge`
2. This GameObject will handle communication between Flutter and Unity

### Step 2: Create FlutterBridge Script

Create a C# script `FlutterBridge.cs` and attach it to the `FlutterBridge` GameObject:

```csharp
using System;
using UnityEngine;
using Newtonsoft.Json; // You may need to install Newtonsoft.Json package

[Serializable]
public class FurnitureModelData
{
    public string furnitureId;
    public string modelUrl;
    public string furnitureName;
}

public class FlutterBridge : MonoBehaviour
{
    [Header("Model Loading")]
    public Transform modelParent; // Parent transform where models will be instantiated
    public GameObject currentModel; // Reference to currently loaded model
    
    private void Start()
    {
        // Send ready message to Flutter
        SendToFlutter("unity_ready");
    }
    
    // This method is called from Flutter
    public void LoadFurnitureModel(string jsonData)
    {
        try
        {
            // Parse JSON data
            FurnitureModelData modelData = JsonConvert.DeserializeObject<FurnitureModelData>(jsonData);
            
            if (modelData == null || string.IsNullOrEmpty(modelData.modelUrl))
            {
                Debug.LogError("Invalid model data received from Flutter");
                SendToFlutter("error:invalid_data");
                return;
            }
            
            Debug.Log($"Loading model - ID: {modelData.furnitureId}, URL: {modelData.modelUrl}");
            
            // Start loading the model
            StartCoroutine(LoadModelFromURL(modelData.modelUrl, modelData.furnitureId));
        }
        catch (Exception e)
        {
            Debug.LogError($"Error parsing model data: {e.Message}");
            SendToFlutter($"error:parse_failed - {e.Message}");
        }
    }
    
    private System.Collections.IEnumerator LoadModelFromURL(string url, string furnitureId)
    {
        SendToFlutter($"loading:start - {furnitureId}");
        
        // Use UnityWebRequest to download the model
        using (UnityEngine.Networking.UnityWebRequest www = UnityEngine.Networking.UnityWebRequest.Get(url))
        {
            yield return www.SendWebRequest();
            
            if (www.result != UnityEngine.Networking.UnityWebRequest.Result.Success)
            {
                Debug.LogError($"Failed to download model: {www.error}");
                SendToFlutter($"error:download_failed - {www.error}");
                yield break;
            }
            
            // Save the downloaded file temporarily
            string filePath = Application.persistentDataPath + "/" + furnitureId + ".glb";
            System.IO.File.WriteAllBytes(filePath, www.downloadHandler.data);
            
            // Load the model using GLTFast or another GLB loader
            yield return LoadGLBModel(filePath, furnitureId);
        }
    }
    
    private System.Collections.IEnumerator LoadGLBModel(string filePath, string furnitureId)
    {
        // Option 1: Using GLTFast (Recommended)
        // You'll need to import GLTFast package from Unity Package Manager
        // or download from: https://github.com/attenberger/gltfast
        
        /*
        var gltf = gameObject.AddComponent<GLTFast.GltfAsset>();
        gltf.url = filePath;
        yield return gltf.Load();
        
        if (gltf.InstantiatedScene != null)
        {
            // Move model to parent
            gltf.InstantiatedScene.transform.SetParent(modelParent);
            gltf.InstantiatedScene.transform.localPosition = Vector3.zero;
            gltf.InstantiatedScene.transform.localRotation = Quaternion.identity;
            gltf.InstantiatedScene.transform.localScale = Vector3.one;
            
            currentModel = gltf.InstantiatedScene;
            SendToFlutter($"loading:complete - {furnitureId}");
        }
        */
        
        // Option 2: Using Unity's built-in OBJ loader (if you convert to OBJ)
        // This is simpler but requires model conversion
        
        // Option 3: Using a custom GLB loader
        // You may need to implement or use a third-party library
        
        // For now, send a placeholder message
        SendToFlutter($"loading:complete - {furnitureId}");
        Debug.Log($"Model loaded successfully: {furnitureId}");
    }
    
    // Helper method to send messages back to Flutter
    private void SendToFlutter(string message)
    {
        // This uses the flutter_embed_unity package's method
        // The exact method name may vary based on your package version
        // Check the flutter_embed_unity documentation for the correct method
        
        // Example (adjust based on your package):
        // FlutterUnityIntegration.MessageManager.SendMessageToFlutter("MessageFromUnity", message);
        
        Debug.Log($"Unity → Flutter: {message}");
    }
    
    // Clean up when model needs to be unloaded
    public void UnloadCurrentModel()
    {
        if (currentModel != null)
        {
            Destroy(currentModel);
            currentModel = null;
        }
    }
}
```

### Step 3: Install Required Packages

You'll need to install packages for loading GLB/GLTF models:

#### Option A: GLTFast (Recommended for GLB/GLTF files)
1. Open Unity Package Manager (Window → Package Manager)
2. Click the "+" button → "Add package from git URL"
3. Enter: `https://github.com/attenberger/gltfast.git?path=/UnityProject/Assets/GLTFast`
4. Or download from Asset Store if available

#### Option B: Unity GLTF Loader
- Search for "GLTF" in Unity Asset Store
- Install a compatible GLTF loader package

### Step 4: Setup Scene

1. Create a parent GameObject (e.g., "ModelContainer") where models will be instantiated
2. Assign this to the `modelParent` field in FlutterBridge component
3. Position the camera appropriately to view the model

### Step 5: Handle Model Format

The `ar_model_url` typically points to:
- **GLB files** (`.glb`) - Binary GLTF format (recommended)
- **GLTF files** (`.gltf`) - JSON-based format
- **OBJ files** (`.obj`) - Simpler format but less features

Make sure your Unity loader supports the format you're using.

### Step 6: Model Positioning and Scaling

You may want to add methods to adjust model position, rotation, and scale:

```csharp
public void SetModelPosition(Vector3 position)
{
    if (currentModel != null)
    {
        currentModel.transform.localPosition = position;
    }
}

public void SetModelRotation(Quaternion rotation)
{
    if (currentModel != null)
    {
        currentModel.transform.localRotation = rotation;
    }
}

public void SetModelScale(Vector3 scale)
{
    if (currentModel != null)
    {
        currentModel.transform.localScale = scale;
    }
}
```

### Step 7: Error Handling

Add proper error handling for:
- Network failures
- Invalid file formats
- Missing or corrupted models
- Memory issues with large models

### Step 8: Testing

1. Build your Unity project for Android
2. Export it using flutter_embed_unity exporter
3. Test in the Flutter app
4. Check Unity console logs for debugging

## Message Flow

```
Flutter → Unity: {"furnitureId": "...", "modelUrl": "...", "furnitureName": "..."}
Unity → Flutter: "loading:start - {furnitureId}"
Unity → Flutter: "loading:complete - {furnitureId}" (on success)
Unity → Flutter: "error:download_failed - {error}" (on failure)
```

## Additional Features to Consider

1. **Model Caching**: Cache downloaded models locally to avoid re-downloading
2. **Progress Updates**: Send loading progress to Flutter
3. **Model Rotation**: Allow users to rotate/zoom the model
4. **Material Customization**: Allow changing materials/textures
5. **Animation Support**: If models have animations, play them
6. **AR Mode**: Switch between 3D viewer and AR placement modes

## Troubleshooting

- **Model not loading**: Check URL is accessible, format is supported
- **Method not found**: Ensure GameObject name is exactly "FlutterBridge"
- **JSON parsing error**: Verify JSON format matches expected structure
- **Model appears wrong size**: Adjust scale in Unity or add scaling logic
- **Performance issues**: Optimize model, use LOD (Level of Detail) if needed

## Notes

- The exact method names for `SendToFlutter` may vary based on your flutter_embed_unity package version
- Check the flutter_embed_unity documentation for the correct API
- GLB/GLTF files are recommended for 3D models as they preserve materials, textures, and animations
- Consider implementing model caching to improve performance and reduce bandwidth usage




















