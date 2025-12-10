# AR Features Implementation Plan

This document outlines the detailed implementation plan for remaining AR-related features that are not yet completed.

## Overview

The following features are still pending implementation and require AR (Augmented Reality) capabilities:

1. Room scanning to get actual room dimensions
2. AR feature in landscape mode
3. Furniture should not turn red if no obstacles detected
4. Add dimension labels (length, width, height)
5. Ensure proper furniture positioning (front view visible in AR)
6. Option to turn obstacle detection on/off (UI already exists, needs AR integration)
7. 3D model immediately shown after custom design approval
8. Add perspective feature (top view, side view, etc.) after approval

---

## 1. Room Scanning to Get Actual Room Dimensions

### Status: ❌ Not Implemented

### Description
Users should be able to scan their room using AR to get actual room dimensions before placing furniture.

### Technical Requirements

#### Dependencies
- ARCore (Android) / ARKit (iOS)
- AR plugin: `arcore_flutter_plugin` or `arkit_flutter_plugin` or `ar_flutter_plugin`
- Permission for camera access
- Device support for AR

#### Implementation Steps

1. **Add AR Dependencies**
   ```yaml
   dependencies:
     ar_flutter_plugin: ^latest_version  # Cross-platform AR plugin
     # OR platform-specific:
     # arcore_flutter_plugin: ^latest_version  # Android only
     # arkit_flutter_plugin: ^latest_version   # iOS only
   ```

2. **Create Room Scanning Service**
   - Location: `lib/services/ar_room_scan_service.dart`
   - Features:
     - Initialize AR session
     - Detect horizontal/vertical planes
     - Track room boundaries
     - Calculate room dimensions (length, width, height)
     - Save room scan data to database

3. **Create Room Scan Screen**
   - Location: `lib/screens/ar_room_scan_screen.dart`
   - Features:
     - AR camera view
     - Plane detection visualization
     - Room scanning UI (start/stop scan)
     - Dimension display (real-time)
     - Save scanned dimensions
     - Manual dimension input (fallback)

4. **Database Schema**
   - Table: `room_scans`
     ```sql
     CREATE TABLE IF NOT EXISTS public.room_scans (
         id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
         customer_id UUID REFERENCES public.customers(id) ON DELETE CASCADE NOT NULL,
         room_name TEXT,
         length DECIMAL(10, 2) NOT NULL, -- in cm or meters
         width DECIMAL(10, 2) NOT NULL,
         height DECIMAL(10, 2),
         unit TEXT DEFAULT 'cm', -- 'cm', 'm', 'ft'
         scan_data JSONB, -- Additional scan data (points, planes, etc.)
         created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL,
         updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL
     );
     ```

5. **Integration Points**
   - Add "Scan Room" option in furniture placement flow
   - Link room scans to furniture placement sessions
   - Use scanned dimensions for furniture size validation

### Estimated Effort: **High** (2-3 weeks)
- AR implementation complexity
- Platform-specific testing (iOS/Android)
- Room detection accuracy tuning

---

## 2. AR Feature in Landscape Mode

### Status: ❌ Not Implemented

### Description
The AR viewer should support landscape orientation for better viewing experience.

### Technical Requirements

#### Dependencies
- Screen orientation control
- Flutter's `SystemChrome.setPreferredOrientations()`

#### Implementation Steps

1. **Update AR Viewer Screen**
   - Location: `lib/screens/ar_viewer_screen.dart` (to be created)
   - Lock orientation to landscape when AR view is active
   - Handle orientation changes gracefully

2. **Orientation Management**
   ```dart
   // In AR viewer screen
   @override
   void initState() {
     super.initState();
     SystemChrome.setPreferredOrientations([
       DeviceOrientation.landscapeLeft,
       DeviceOrientation.landscapeRight,
     ]);
   }
   
   @override
   void dispose() {
     SystemChrome.setPreferredOrientations([
       DeviceOrientation.portraitUp,
       DeviceOrientation.portraitDown,
       DeviceOrientation.landscapeLeft,
       DeviceOrientation.landscapeRight,
     ]);
     super.dispose();
   }
   ```

3. **Android Configuration**
   - Update `AndroidManifest.xml`:
     ```xml
     <activity
       android:name=".MainActivity"
       android:screenOrientation="landscape"
       android:configChanges="orientation|screenSize">
     ```

4. **iOS Configuration**
   - Update `Info.plist`:
     ```xml
     <key>UISupportedInterfaceOrientations</key>
     <array>
       <string>UIInterfaceOrientationLandscapeLeft</string>
       <string>UIInterfaceOrientationLandscapeRight</string>
     </array>
     ```

### Estimated Effort: **Low** (2-3 days)

---

## 3. Furniture Should Not Turn Red If No Obstacles Detected

### Status: ❌ Not Implemented

### Description
When obstacle detection is enabled but no obstacles are detected, furniture should display in normal colors, not red.

### Technical Requirements

#### Dependencies
- AR framework with obstacle detection
- User preferences service (already exists)

#### Implementation Steps

1. **Update AR Rendering Logic**
   - Location: `lib/services/ar_rendering_service.dart` (to be created)
   - Check obstacle detection state from user preferences
   - Only show red indicator when obstacles are actually detected
   - Default to normal furniture color when no obstacles

2. **Obstacle Detection Logic**
   ```dart
   bool _shouldShowObstacleWarning() {
     if (!_obstacleDetectionEnabled) return false;
     if (!_hasDetectedObstacles) return false;
     return true;
   }
   ```

3. **Color Management**
   - Normal state: Original furniture material/texture
   - Obstacle detected: Red tint or outline
   - No obstacles: Normal colors

### Estimated Effort: **Medium** (1 week)

---

## 4. Add Dimension Labels (Length, Width, Height)

### Status: ❌ Not Implemented

### Description
Display dimension labels (length, width, height) on furniture in AR view.

### Technical Requirements

#### Dependencies
- 3D text rendering in AR
- AR overlay/UI system

#### Implementation Steps

1. **Create Dimension Label Widget**
   - Location: `lib/widgets/ar_dimension_label.dart`
   - Features:
     - 3D text overlay in AR space
     - Position labels at furniture edges
     - Show length, width, height values
     - Toggle visibility option

2. **Label Positioning**
   - Calculate furniture edges in 3D space
   - Position labels at appropriate locations:
     - Length: Along longest edge
     - Width: Along second longest edge
     - Height: Along vertical edge

3. **Integration with AR Viewer**
   - Add toggle for dimension labels in AR settings
   - Render labels based on furniture data from database
   - Update labels when furniture is moved/resized

4. **Formatting**
   - Display in user's preferred unit (cm, m, ft, inch)
   - Format: "L: 120cm", "W: 60cm", "H: 80cm"
   - Optional: Show all dimensions in corner overlay

### Estimated Effort: **Medium** (1 week)

---

## 5. Ensure Proper Furniture Positioning (Front View Visible in AR)

### Status: ❌ Not Implemented

### Description
When furniture is placed in AR, ensure the front view is visible and properly oriented.

### Technical Requirements

#### Dependencies
- AR positioning/rotation system
- Furniture metadata (front face definition)

#### Implementation Steps

1. **Database Enhancement**
   - Add `front_view_direction` to `furniture` table:
     ```sql
     ALTER TABLE public.furniture
     ADD COLUMN IF NOT EXISTS front_view_direction JSONB;
     -- Example: {"x": 0, "y": 0, "z": -1} (facing forward)
     ```

2. **Furniture Placement Logic**
   - Location: `lib/services/ar_placement_service.dart` (to be created)
   - Calculate initial rotation based on front view direction
   - Align furniture front face with camera/view direction
   - Allow user to rotate but provide "reset to front view" button

3. **AR Placement UI**
   - Add rotation controls
   - Show front view indicator (arrow or highlight)
   - Auto-orient button to align front view

4. **Furniture Metadata**
   - Define front view direction when adding furniture
   - Default: Assume front is facing negative Z or positive X
   - Allow admin to set front view direction in furniture management

### Estimated Effort: **Medium** (1 week)

---

## 6. Option to Turn Obstacle Detection On/Off

### Status: ⚠️ Partial (UI exists, needs AR integration)

### Description
Users should be able to toggle obstacle detection feature. UI already exists in AR Settings screen, but needs integration with AR viewer.

### Technical Requirements

#### Dependencies
- User preferences service (already exists)
- AR obstacle detection system

#### Implementation Steps

1. **Read Preference in AR Viewer**
   - Location: `lib/screens/ar_viewer_screen.dart` (to be created)
   - Load obstacle detection preference on screen init
   - Listen to preference changes

2. **Toggle Obstacle Detection**
   ```dart
   Future<void> _loadObstacleDetectionSetting() async {
     final preferences = await _preferencesService.getUserPreferences();
     setState(() {
       _obstacleDetectionEnabled = 
           preferences['obstacle_detection_enabled'] ?? true;
     });
     // Apply to AR session
     _arSession.setObstacleDetection(_obstacleDetectionEnabled);
   }
   ```

3. **Real-time Updates**
   - If user changes setting while in AR view, apply immediately
   - Update AR session obstacle detection state

4. **Visual Feedback**
   - Show indicator when obstacle detection is on/off
   - Display current state in AR view UI

### Estimated Effort: **Low** (2-3 days)

---

## 7. 3D Model Immediately Shown After Custom Design Approval

### Status: ❌ Not Implemented

### Description
After admin approves a custom design, a 3D model should be automatically generated and shown to the customer.

### Technical Requirements

#### Dependencies
- 3D model generation service (external API or library)
- 3D model storage (Supabase Storage)
- 3D model viewer component

#### Implementation Steps

1. **3D Model Generation Service**
   - Location: `lib/services/model_generation_service.dart`
   - Options:
     - **Option A**: Use external API (e.g., Blender Cloud, Sketchfab API)
     - **Option B**: Pre-generated models library
     - **Option C**: Simple parametric 3D model generator based on specifications

2. **Database Enhancement**
   - Add `model_3d_url` to `custom_designs` table:
     ```sql
     ALTER TABLE public.custom_designs
     ADD COLUMN IF NOT EXISTS model_3d_url TEXT;
     ADD COLUMN IF NOT EXISTS model_generated_at TIMESTAMP WITH TIME ZONE;
     ```

3. **Model Generation Workflow**
   - Trigger when admin approves custom design
   - Generate 3D model based on specifications (dimensions, materials, etc.)
   - Upload to Supabase Storage
   - Update custom design record with model URL
   - Notify customer (push notification or email)

4. **Display 3D Model**
   - Create 3D model viewer component
   - Location: `lib/widgets/model_viewer.dart`
   - Options:
     - Use `model_viewer` package (web-based viewer)
     - Use `flutter_3d_controller` or similar
     - Display in AR viewer

5. **Admin Integration**
   - Add "Generate 3D Model" button in custom design management
   - Or auto-generate on approval
   - Show generation status (pending, in progress, completed, failed)

### Estimated Effort: **High** (2-3 weeks)
- Depends on 3D model generation solution
- May require external service integration
- Testing with various design specifications

---

## 8. Add Perspective Feature (Top View, Side View, etc.) After Approval

### Status: ❌ Not Implemented

### Description
After a custom design is approved, allow viewing from different perspectives (top, side, front, back, etc.).

### Technical Requirements

#### Dependencies
- 3D model viewer (from feature #7)
- Camera control system

#### Implementation Steps

1. **Create Perspective Controller**
   - Location: `lib/widgets/ar_perspective_controller.dart`
   - Features:
     - Camera position presets
     - Smooth camera transitions
     - Perspective buttons (Top, Front, Side, Back, Isometric)

2. **Perspective Presets**
   ```dart
   enum Perspective {
     top,      // Camera above, looking down
     front,    // Camera in front
     side,     // Camera to the side
     back,     // Camera behind
     isometric // 3/4 view
   }
   ```

3. **UI Controls**
   - Add perspective buttons to 3D model viewer
   - Quick perspective switching
   - Smooth animation between perspectives
   - Reset to default view button

4. **Integration**
   - Add to custom design detail screen
   - Show after design approval
   - Also available in AR viewer

5. **Camera Control**
   - Manual rotation/pan/zoom still available
   - Perspective buttons set camera to preset positions
   - Can switch between presets and manual control

### Estimated Effort: **Medium** (1 week)

---

## Implementation Priority

### Phase 1: Foundation (Week 1-2)
1. ✅ AR Settings UI (Already Done)
2. AR Viewer Basic Implementation
3. Landscape Mode Support
4. Obstacle Detection Toggle Integration

### Phase 2: Core Features (Week 3-4)
5. Obstacle Detection Logic (no red when no obstacles)
6. Dimension Labels
7. Furniture Positioning (front view)

### Phase 3: Advanced Features (Week 5-7)
8. Room Scanning
9. 3D Model Generation
10. Perspective Features

---

## Required Packages/Dependencies

```yaml
dependencies:
  # AR Support
  ar_flutter_plugin: ^latest_version  # Cross-platform
  # OR platform-specific:
  # arcore_flutter_plugin: ^latest_version  # Android
  # arkit_flutter_plugin: ^latest_version   # iOS
  
  # 3D Model Viewing
  model_viewer: ^latest_version        # For web-based 3D viewer
  flutter_3d_controller: ^latest_version  # Alternative 3D viewer
  
  # Screen Orientation
  # Built-in: SystemChrome (no package needed)
  
  # Image Processing (for obstacle detection)
  # camera: ^latest_version (might be included in AR plugin)
```

---

## Database Migrations Required

1. **Room Scans Table** (see feature #1)
2. **Custom Designs Enhancement** (see feature #7)
3. **Furniture Front View Direction** (see feature #5)

---

## Testing Requirements

1. **AR Features**
   - Test on multiple devices (iOS/Android)
   - Test AR capability detection
   - Test performance with different furniture models
   - Test obstacle detection accuracy

2. **Room Scanning**
   - Test in different room sizes
   - Test dimension accuracy
   - Test edge cases (irregular rooms)

3. **3D Model Generation**
   - Test with various design specifications
   - Test model quality
   - Test generation time/performance

4. **User Experience**
   - Test orientation changes
   - Test preference persistence
   - Test UI responsiveness

---

## Notes

- AR features require devices with AR support (ARKit for iOS, ARCore for Android)
- Some features may need platform-specific implementations
- Consider fallback options for devices without AR support
- Test thoroughly on physical devices (AR cannot be tested in simulators/emulators)
- Consider performance implications of AR rendering

---

## Resources

- AR Flutter Plugin: https://pub.dev/packages/ar_flutter_plugin
- ARCore Documentation: https://developers.google.com/ar
- ARKit Documentation: https://developer.apple.com/augmented-reality/
- Model Viewer: https://pub.dev/packages/model_viewer

